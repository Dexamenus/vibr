package id.ac.harkatnegeri.vibr

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    companion object {
        private const val DOWNLOADS_CHANNEL = "id.ac.harkatnegeri.vibr/downloads"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DOWNLOADS_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "saveToDownloadsVibr") {
                    val bytes = call.argument<ByteArray>("bytes")
                    val filename = call.argument<String>("filename")
                    val mimeType = call.argument<String>("mimeType") ?: "image/png"
                    if (bytes == null || filename.isNullOrBlank()) {
                        result.error(
                            "INVALID_ARGS",
                            "bytes and filename are required",
                            null
                        )
                        return@setMethodCallHandler
                    }
                    try {
                        val savedPath = saveFileToDownloadsVibr(bytes, filename, mimeType)
                        result.success(savedPath)
                    } catch (e: Exception) {
                        result.error(
                            "SAVE_FAILED",
                            e.message ?: "Gagal menyimpan file ke Download/vibr",
                            null
                        )
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun saveFileToDownloadsVibr(
        bytes: ByteArray,
        filename: String,
        mimeType: String
    ): String {
        val safeName = filename.replace(Regex("[^a-zA-Z0-9._-]"), "_")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = applicationContext.contentResolver
            val relativePath = "${Environment.DIRECTORY_DOWNLOADS}${File.separator}vibr"
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, safeName)
                put(MediaStore.Downloads.MIME_TYPE, mimeType)
                put(MediaStore.Downloads.RELATIVE_PATH, relativePath)
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Tidak dapat membuat file di Download/vibr.")
            try {
                resolver.openOutputStream(uri)?.use { stream ->
                    stream.write(bytes)
                    stream.flush()
                } ?: throw IllegalStateException("Tidak dapat menulis ke Download/vibr.")
                values.clear()
                values.put(MediaStore.Downloads.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                throw e
            }
            return "Download/vibr/$safeName"
        } else {
            @Suppress("DEPRECATION")
            val downloadsDir = Environment.getExternalStoragePublicDirectory(
                Environment.DIRECTORY_DOWNLOADS
            )
            val vibrDir = File(downloadsDir, "vibr")
            if (!vibrDir.exists() && !vibrDir.mkdirs()) {
                throw IllegalStateException("Tidak dapat membuat folder Download/vibr.")
            }
            val outFile = File(vibrDir, safeName)
            FileOutputStream(outFile).use { stream ->
                stream.write(bytes)
                stream.flush()
            }
            return outFile.absolutePath
        }
    }
}
