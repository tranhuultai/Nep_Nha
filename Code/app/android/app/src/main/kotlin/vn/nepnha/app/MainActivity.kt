package vn.nepnha.app

import android.content.ActivityNotFoundException
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    // Story 3.3 AC4: Google Calendar nhận tệp .ics qua ACTION_VIEW, không qua bảng chia sẻ (ACTION_SEND).
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vn.nepnha.app/open_file")
            .setMethodCallHandler { call, result ->
                if (call.method != "view") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val bytes = call.argument<ByteArray>("bytes")
                val name = call.argument<String>("name")?.let { File(it).name }
                val mime = call.argument<String>("mime")
                if (bytes == null || name.isNullOrEmpty() || mime == null) {
                    result.error("bad-args", null, null)
                    return@setMethodCallHandler
                }
                val dir = File(cacheDir, "open").apply { mkdirs() }
                val file = File(dir, name).apply { writeBytes(bytes) }
                val uri = FileProvider.getUriForFile(this, "$packageName.files", file)
                val intent = Intent(Intent.ACTION_VIEW)
                    .setDataAndType(uri, mime)
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                try {
                    startActivity(intent)
                    result.success(true)
                } catch (e: ActivityNotFoundException) {
                    result.success(false)
                }
            }
    }
}
