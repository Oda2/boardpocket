package com.oda2.boardpocket

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "boardpocket/ai_apps"
    private val aiPackages = listOf(
        "com.google.android.apps.bard",
        "com.openai.chatgpt",
        "com.anthropic.claude",
        "com.deepseek.chat",
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "installedAiApps" -> {
                        result.success(aiPackages.filter { isPackageInstalled(it) })
                    }
                    "openApp" -> {
                        val packageName = call.argument<String>("package")
                        val url = call.argument<String>("url")
                        if (packageName == null) {
                            result.success(false)
                        } else {
                            result.success(openApp(packageName, url))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "boardpocket/video_reel",
        ).setMethodCallHandler { call, result ->
            if (call.method != "encodeReel") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val frames = call.argument<List<ByteArray>>("frames")
            val width = call.argument<Int>("width") ?: 0
            val height = call.argument<Int>("height") ?: 0
            val fps = call.argument<Int>("fps") ?: 15
            if (frames.isNullOrEmpty() || width <= 0 || height <= 0) {
                result.error("BAD_ARGS", "Missing frames or size", null)
                return@setMethodCallHandler
            }
            Thread {
                try {
                    val bytes = VideoReelEncoder.encode(
                        applicationContext,
                        frames,
                        width,
                        height,
                        fps,
                    )
                    runOnUiThread { result.success(bytes) }
                } catch (e: Throwable) {
                    runOnUiThread {
                        result.error("ENCODE_FAILED", e.message ?: "encode failed", null)
                    }
                }
            }.start()
        }
    }

    private fun isPackageInstalled(packageName: String): Boolean =
        packageManager.getLaunchIntentForPackage(packageName) != null

    private fun openApp(packageName: String, url: String?): Boolean {
        return try {
            val intent = if (url != null) {
                Intent(Intent.ACTION_VIEW, Uri.parse(url)).setPackage(packageName)
            } else {
                packageManager.getLaunchIntentForPackage(packageName) ?: return false
            }
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        } catch (e: SecurityException) {
            false
        }
    }
}
