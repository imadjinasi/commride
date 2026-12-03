package io.github.imadjinasi.commride_mobile

import android.media.AudioManager
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// Media keys let Riders control whatever music app is playing without the
// notification-access permission that reading track details would need.
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        IntercomService.register(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "commride/media_keys")
            .setMethodCallHandler { call, result ->
                val audio = getSystemService(AUDIO_SERVICE) as AudioManager
                if (call.method == "isMusicActive") {
                    // Whether any app is playing audio; needs no permission.
                    result.success(audio.isMusicActive)
                    return@setMethodCallHandler
                }
                val code = when (call.arguments as? String) {
                    "previous" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
                    "playPause" -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
                    "next" -> KeyEvent.KEYCODE_MEDIA_NEXT
                    else -> null
                }
                if (call.method != "send" || code == null) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, code))
                audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, code))
                result.success(null)
            }
    }
}
