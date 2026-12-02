package com.example.ai_watch

import io.flutter.embedding.android.FlutterActivity

class StartVoiceModeActivity : MainActivity() {
    override fun getInitialRoute(): String {
        return "/voice-mode"
    }
}
