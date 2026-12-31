import AVFoundation
import CoreGraphics
import CoreVideo
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "boardpocket/video_reel",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "encodeReel" else {
        result(FlutterMethodNotImplemented)
        return
      }
      self?.handleEncodeReel(call: call, result: result)
    }
  }

  private func handleEncodeReel(call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let args = call.arguments as? [String: Any],
          let frames = args["frames"] as? [FlutterStandardTypedData],
          !frames.isEmpty,
          let width = args["width"] as? Int,
          let height = args["height"] as? Int,
          width > 0, height > 0 else {
      result(FlutterError(code: "BAD_ARGS", message: "Missing frames or size", details: nil))
      return
    }
    let fps = (args["fps"] as? Int) ?? 15
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        let bytes = try Self.encode(
          frames: frames.map { $0.data },
          width: width,
          height: height,
          fps: max(1, fps)
        )
        DispatchQueue.main.async {
          result(FlutterStandardTypedData(bytes: bytes))
        }
      } catch {
        DispatchQueue.main.async {
          result(FlutterError(code: "ENCODE_FAILED", message: error.localizedDescription, details: nil))
        }
      }
    }
  }

  private static func encode(
    frames: [Data],
    width: Int,
    height: Int,
    fps: Int
  ) throws -> Data {
    let url = URL(fileURLWithPath: NSTemporaryDirectory())
      .appendingPathComponent("boardpocket_reel_\(UUID().uuidString).mp4")
    try? FileManager.default.removeItem(at: url)
    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
    let settings: [String: Any] = [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: width,
      AVVideoHeightKey: height,
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: width * height * 5,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
        AVVideoMaxKeyFrameIntervalKey: fps,
      ],
    ]
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
    input.expectsMediaDataInRealTime = false
    let attributes: [String: Any] = [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
      kCVPixelBufferWidthKey as String: width,
      kCVPixelBufferHeightKey as String: height,
    ]
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input,
      sourcePixelBufferAttributes: attributes
    )
    guard writer.canAdd(input) else {
      throw NSError(domain: "BoardPocketReel", code: 1)
    }
    writer.add(input)
    guard writer.startWriting() else {
      throw writer.error ?? NSError(domain: "BoardPocketReel", code: 2)
    }
    writer.startSession(atSourceTime: .zero)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    for (index, frame) in frames.enumerated() {
      while !input.isReadyForMoreMediaData {
        Thread.sleep(forTimeInterval: 0.002)
      }
      guard let provider = CGDataProvider(data: frame as CFData),
            let image = CGImage(
              pngDataProviderSource: provider,
              decode: nil,
              shouldInterpolate: true,
              intent: .defaultIntent
            ),
            let pool = adaptor.pixelBufferPool else {
        continue
      }
      var pixelBufferOut: CVPixelBuffer?
      CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBufferOut)
      guard let pixelBuffer = pixelBufferOut else { continue }
      CVPixelBufferLockBaseAddress(pixelBuffer, [])
      if let context = CGContext(
        data: CVPixelBufferGetBaseAddress(pixelBuffer),
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue |
          CGBitmapInfo.byteOrder32Little.rawValue
      ) {
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
      }
      CVPixelBufferUnlockBaseAddress(pixelBuffer, [])
      let time = CMTime(value: CMTimeValue(index), timescale: CMTimeScale(fps))
      adaptor.append(pixelBuffer, withPresentationTime: time)
    }
    input.markAsFinished()
    let semaphore = DispatchSemaphore(value: 0)
    writer.finishWriting { semaphore.signal() }
    if semaphore.wait(timeout: .now() + 30) == .timedOut {
      writer.cancelWriting()
      try? FileManager.default.removeItem(at: url)
      throw NSError(
        domain: "BoardPocketReel",
        code: 4,
        userInfo: [NSLocalizedDescriptionKey: "Video encoder timed out"]
      )
    }
    guard writer.status == .completed else {
      throw writer.error ?? NSError(domain: "BoardPocketReel", code: 3)
    }
    let bytes = try Data(contentsOf: url)
    try? FileManager.default.removeItem(at: url)
    return bytes
  }
}
