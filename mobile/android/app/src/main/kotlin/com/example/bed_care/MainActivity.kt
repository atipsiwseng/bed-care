package com.example.bed_care

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "bed_care/button_sound")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> {
                        ButtonTone.play(call.argument<Double>("gain") ?: 0.7)
                        result.success(null)
                    }
                    "speak" -> {
                        ButtonSpeech.speak(
                            this,
                            call.argument<String>("text") ?: "",
                            (call.argument<Double>("volume") ?: 0.7).toFloat(),
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "bed_care/watch")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        CareWatch.start(this, call.argument<String>("token"))
                        result.success(null)
                    }
                    "stop" -> {
                        CareWatch.stop(this)
                        result.success(null)
                    }
                    "enabled" -> result.success(CareWatch.enabled(this))
                    else -> result.notImplemented()
                }
            }
    }
}
