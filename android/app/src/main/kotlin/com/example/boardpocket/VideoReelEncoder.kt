package com.oda2.boardpocket

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File
import java.nio.ByteBuffer

/**
 * Encodes captured 9:16 PNG frames into an H.264 MP4 using the
 * platform MediaCodec + MediaMuxer, with no extra dependencies.
 */
object VideoReelEncoder {
    fun encode(
        context: Context,
        frames: List<ByteArray>,
        width: Int,
        height: Int,
        fps: Int,
    ): ByteArray {
        require(frames.isNotEmpty()) { "No frames" }
        val outputFile = File.createTempFile("boardpocket_reel_", ".mp4", context.cacheDir)
        val format = MediaFormat.createVideoFormat(
            MediaFormat.MIMETYPE_VIDEO_AVC,
            width,
            height,
        ).apply {
            setInteger(
                MediaFormat.KEY_COLOR_FORMAT,
                MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible,
            )
            setInteger(MediaFormat.KEY_BIT_RATE, width * height * 5)
            setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }
        val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        val muxer = MediaMuxer(outputFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var muxerStarted = false
        var trackIndex = -1
        val info = MediaCodec.BufferInfo()
        try {
            codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()

            fun writeOutput(outIndex: Int): Boolean {
                val buffer: ByteBuffer? = codec.getOutputBuffer(outIndex)
                if ((info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) {
                    info.size = 0
                }
                if (buffer != null && info.size > 0 && muxerStarted) {
                    val end = minOf(info.offset + info.size, buffer.capacity())
                    if (end > info.offset) {
                        buffer.position(info.offset)
                        buffer.limit(end)
                        muxer.writeSampleData(trackIndex, buffer, info)
                    }
                }
                val eos = (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                codec.releaseOutputBuffer(outIndex, false)
                return eos
            }

            fun drain(endOfStream: Boolean) {
                val deadline = System.currentTimeMillis() + if (endOfStream) 30_000 else 5_000
                while (true) {
                    if (System.currentTimeMillis() > deadline) {
                        throw IllegalStateException("MediaCodec drain timed out")
                    }
                    val outIndex = codec.dequeueOutputBuffer(info, 10_000)
                    if (outIndex == MediaCodec.INFO_TRY_AGAIN_LATER) {
                        if (!endOfStream) return
                    } else if (outIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                        if (!muxerStarted) {
                            trackIndex = muxer.addTrack(codec.outputFormat)
                            muxer.start()
                            muxerStarted = true
                        }
                    } else if (outIndex >= 0) {
                        if (writeOutput(outIndex)) return
                    } else if (outIndex != MediaCodec.INFO_OUTPUT_BUFFERS_CHANGED) {
                        if (!endOfStream) return
                    }
                }
            }

            val pixels = IntArray(width * height)
            val frameDurationUs = 1_000_000L / fps.coerceAtLeast(1)
            frames.forEachIndexed { index, png ->
                val decoded = BitmapFactory.decodeByteArray(png, 0, png.size)
                    ?: throw IllegalArgumentException("Invalid frame $index")
                val bitmap = if (decoded.width == width && decoded.height == height) {
                    decoded
                } else {
                    Bitmap.createScaledBitmap(decoded, width, height, true).also {
                        if (it !== decoded) decoded.recycle()
                    }
                }
                bitmap.getPixels(pixels, 0, width, 0, 0, width, height)
                bitmap.recycle()
                while (true) {
                    val inIndex = codec.dequeueInputBuffer(10_000)
                    if (inIndex >= 0) {
                        val image = codec.getInputImage(inIndex)
                            ?: throw IllegalStateException("No input image")
                        fillYuv(image, pixels, width, height)
                        codec.queueInputBuffer(
                            inIndex,
                            0,
                            width * height * 3 / 2,
                            index * frameDurationUs,
                            0,
                        )
                        break
                    }
                    drain(false)
                }
                drain(false)
            }
            while (true) {
                val inIndex = codec.dequeueInputBuffer(10_000)
                if (inIndex >= 0) {
                    codec.queueInputBuffer(
                        inIndex,
                        0,
                        0,
                        frames.size * frameDurationUs,
                        MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                    )
                    break
                }
                drain(false)
            }
            drain(true)
        } finally {
            try {
                codec.stop()
            } catch (_: Exception) {
            }
            codec.release()
            try {
                if (muxerStarted) muxer.stop()
                muxer.release()
            } catch (_: Exception) {
            }
        }
        val bytes = outputFile.readBytes()
        outputFile.delete()
        return bytes
    }

    private fun fillYuv(image: android.media.Image, pixels: IntArray, width: Int, height: Int) {
        val yPlane = image.planes[0]
        val uPlane = image.planes[1]
        val vPlane = image.planes[2]
        val yBuffer = yPlane.buffer
        val uBuffer = uPlane.buffer
        val vBuffer = vPlane.buffer
        val yRow = yPlane.rowStride
        val yPixel = yPlane.pixelStride
        val uRow = uPlane.rowStride
        val uPixel = uPlane.pixelStride
        val vRow = vPlane.rowStride
        val vPixel = vPlane.pixelStride
        for (row in 0 until height) {
            val rowOffset = row * width
            for (col in 0 until width) {
                val color = pixels[rowOffset + col]
                val r = (color shr 16) and 0xff
                val g = (color shr 8) and 0xff
                val b = color and 0xff
                val y = (((66 * r + 129 * g + 25 * b + 128) shr 8) + 16).coerceIn(0, 255)
                yBuffer.put(row * yRow + col * yPixel, y.toByte())
                if ((row and 1) == 0 && (col and 1) == 0) {
                    val u = (((-38 * r - 74 * g + 112 * b + 128) shr 8) + 128).coerceIn(0, 255)
                    val v = (((112 * r - 94 * g - 18 * b + 128) shr 8) + 128).coerceIn(0, 255)
                    val chromaRow = row / 2
                    val chromaCol = col / 2
                    uBuffer.put(chromaRow * uRow + chromaCol * uPixel, u.toByte())
                    vBuffer.put(chromaRow * vRow + chromaCol * vPixel, v.toByte())
                }
            }
        }
    }
}
