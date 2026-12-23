package com.cloudsoftware.photoforge

import android.content.ContentValues
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "product_studio/gallery")
            .setMethodCallHandler { call, result ->
                if (call.method != "savePng") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val bytes = call.argument<ByteArray>("bytes")
                if (bytes == null || bytes.isEmpty()) {
                    result.error("INVALID_IMAGE", "Image is empty", null)
                    return@setMethodCallHandler
                }
                Thread {
                    val resolver = applicationContext.contentResolver
                    var uri: android.net.Uri? = null
                    try {
                        val values = ContentValues().apply {
                            put(MediaStore.Images.Media.DISPLAY_NAME, "Product_${System.currentTimeMillis()}.png")
                            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                            put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/ProductStudio")
                            put(MediaStore.Images.Media.IS_PENDING, 1)
                        }
                        uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                            ?: error("Could not create image")
                        resolver.openOutputStream(uri)?.use { it.write(bytes) }
                            ?: error("Could not open image")
                        val ready = ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) }
                        resolver.update(uri, ready, null, null)
                        val saved = uri.toString()
                        runOnUiThread { result.success(saved) }
                    } catch (e: Exception) {
                        uri?.let { try { resolver.delete(it, null, null) } catch (_: Exception) {} }
                        runOnUiThread { result.error("SAVE_FAILED", e.message, null) }
                    }
                }.start()
            }
    }
}