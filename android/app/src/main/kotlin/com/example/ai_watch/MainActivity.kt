package com.example.ai_watch

import android.app.Activity
import android.app.RemoteInput
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Parcelable
import android.provider.Settings
import android.speech.RecognizerIntent
import android.view.InputDevice
import android.view.MotionEvent
import android.view.ViewConfiguration
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

open class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_WATCH = "ai_watch/watch_assistant"
        private const val CHANNEL_ROTARY = "ai_watch/rotary_events"
        private const val CHANNEL_LIVE_AUDIO = "ai_watch/live_audio"
        private const val CHANNEL_LIVE_AUDIO_EVENTS = "ai_watch/live_audio_events"

        private const val REQ_REMOTE_INPUT = 4101
        private const val REQ_VOICE_INPUT = 4102
        private const val REMOTE_INPUT_KEY = "ai_watch_text_input"
    }

    private var rotaryEventSink: EventChannel.EventSink? = null
    private var liveAudioEngine: LiveAudioEngine? = null

    private var pendingRemoteInputResult: MethodChannel.Result? = null
    private var pendingVoiceInputResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val engine = LiveAudioEngine(applicationContext)
        liveAudioEngine = engine

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_WATCH).setMethodCallHandler { call, result ->
            when (call.method) {
                "getLaunchableApps" -> result.success(getLaunchableApps())
                "openApp" -> {
                    val packageName = call.argument<String>("packageName")
                    if (packageName.isNullOrBlank()) {
                        result.error("invalid_args", "packageName is required", null)
                    } else {
                        result.success(openApp(packageName))
                    }
                }
                "startThinkingStatus" -> {
                    val label = call.argument<String>("label") ?: "Thinking..."
                    result.success(startThinkingStatus(label))
                }
                "stopThinkingStatus" -> result.success(stopThinkingStatus())
                "openAssistantSettings" -> result.success(openAssistantSettings())
                "isWatchDevice" -> result.success(isWatchDevice())
                "openRemoteInput" -> {
                    val hint = call.argument<String>("hint") ?: "Message"
                    openRemoteInput(hint, result)
                }
                "startSystemVoiceInput" -> {
                    val locale = call.argument<String>("locale") ?: Locale.getDefault().toLanguageTag()
                    val prompt = call.argument<String>("prompt") ?: "Speak..."
                    startSystemVoiceInput(locale, prompt, result)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_ROTARY).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    rotaryEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    rotaryEventSink = null
                }
            }
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_LIVE_AUDIO).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> result.success(engine.start())
                "stop" -> {
                    engine.stop()
                    result.success(true)
                }
                "playChunk" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    if (bytes != null) {
                        engine.playPcmChunk(bytes)
                    }
                    result.success(true)
                }
                "interrupt" -> {
                    engine.interruptPlayback()
                    result.success(true)
                }
                "setMicMuted" -> {
                    val muted = call.argument<Boolean>("muted") ?: false
                    engine.setMicMuted(muted)
                    result.success(true)
                }
                "setSpeakerMuted" -> {
                    val muted = call.argument<Boolean>("muted") ?: false
                    engine.setSpeakerMuted(muted)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_LIVE_AUDIO_EVENTS).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    engine.setEventSink(events)
                }

                override fun onCancel(arguments: Any?) {
                    engine.setEventSink(null)
                }
            }
        )
    }

    override fun onGenericMotionEvent(event: MotionEvent?): Boolean {
        if (event != null &&
            event.action == MotionEvent.ACTION_SCROLL &&
            event.isFromSource(InputDevice.SOURCE_ROTARY_ENCODER)
        ) {
            val sink = rotaryEventSink
            if (sink != null) {
                val scrollFactor = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    ViewConfiguration.get(this).scaledVerticalScrollFactor
                } else {
                    64f
                }
                val delta = -event.getAxisValue(MotionEvent.AXIS_SCROLL) * scrollFactor
                sink.success(delta.toDouble())
                return true
            }
        }
        return super.onGenericMotionEvent(event)
    }

    private fun isWatchDevice(): Boolean {
        return packageManager.hasSystemFeature(PackageManager.FEATURE_WATCH)
    }

    private fun openRemoteInput(hint: String, result: MethodChannel.Result) {
        if (!isWatchDevice()) {
            result.success(null)
            return
        }
        if (pendingRemoteInputResult != null) {
            pendingRemoteInputResult?.success(null)
            pendingRemoteInputResult = null
        }

        val remoteInput = RemoteInput.Builder(REMOTE_INPUT_KEY)
            .setLabel(hint)
            .build()

        val intent = Intent("com.google.android.wearable.action.REMOTE_INPUT").apply {
            putExtra("com.google.android.wearable.extra.REMOTE_INPUTS", arrayOf<Parcelable>(remoteInput))
            putExtra("android.support.wearable.input.extra.TITLE", hint)
        }

        if (intent.resolveActivity(packageManager) == null) {
            result.success(null)
            return
        }

        pendingRemoteInputResult = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQ_REMOTE_INPUT)
        } catch (_: Exception) {
            pendingRemoteInputResult = null
            result.success(null)
        }
    }

    private fun startSystemVoiceInput(locale: String, prompt: String, result: MethodChannel.Result) {
        if (pendingVoiceInputResult != null) {
            pendingVoiceInputResult?.success(null)
            pendingVoiceInputResult = null
        }

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
            putExtra(RecognizerIntent.EXTRA_PROMPT, prompt)
        }

        if (intent.resolveActivity(packageManager) == null) {
            result.success(null)
            return
        }

        pendingVoiceInputResult = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQ_VOICE_INPUT)
        } catch (_: Exception) {
            pendingVoiceInputResult = null
            result.success(null)
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQ_REMOTE_INPUT) {
            val res = pendingRemoteInputResult
            pendingRemoteInputResult = null
            if (res != null) {
                if (resultCode == Activity.RESULT_OK && data != null) {
                    val bundle = RemoteInput.getResultsFromIntent(data)
                    val text = bundle?.getCharSequence(REMOTE_INPUT_KEY)?.toString()
                    res.success(text ?: "")
                } else {
                    res.success("__CANCELLED__")
                }
            }
            return
        }

        if (requestCode == REQ_VOICE_INPUT) {
            val res = pendingVoiceInputResult
            pendingVoiceInputResult = null
            if (res != null) {
                if (resultCode == Activity.RESULT_OK && data != null) {
                    val matches = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                    res.success(matches?.firstOrNull() ?: "")
                } else {
                    res.success("")
                }
            }
            return
        }

        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        pendingRemoteInputResult?.success(null)
        pendingRemoteInputResult = null
        pendingVoiceInputResult?.success(null)
        pendingVoiceInputResult = null
        liveAudioEngine?.release()
        liveAudioEngine = null
        rotaryEventSink = null
        super.onDestroy()
    }

    private fun getLaunchableApps(): List<Map<String, String>> {
        val launchIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val activities = queryLaunchableActivities(launchIntent)
        val appMap = linkedMapOf<String, String>()
        val ownPackage = applicationContext.packageName

        for (resolveInfo in activities) {
            val activityInfo = resolveInfo.activityInfo ?: continue
            val pkg = activityInfo.packageName ?: continue
            if (pkg == ownPackage) continue

            val label = resolveInfo.loadLabel(packageManager)?.toString()?.trim()
            val appName = if (label.isNullOrEmpty()) pkg else label
            if (!appMap.containsKey(pkg)) {
                appMap[pkg] = appName
            }
        }

        return appMap.entries
            .map { entry ->
                mapOf(
                    "packageName" to entry.key,
                    "appName" to entry.value
                )
            }
            .sortedBy { it["appName"]?.lowercase(Locale.getDefault()) ?: "" }
    }

    private fun queryLaunchableActivities(intent: Intent) =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.queryIntentActivities(
                intent,
                PackageManager.ResolveInfoFlags.of(0)
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.queryIntentActivities(intent, 0)
        }

    private fun openApp(packageName: String): Boolean {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName) ?: return false
        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            startActivity(launchIntent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun startThinkingStatus(label: String): Boolean {
        return try {
            val intent = Intent(this, ThinkingStatusService::class.java).apply {
                action = ThinkingStatusService.ACTION_START
                putExtra(ThinkingStatusService.EXTRA_LABEL, label)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                @Suppress("DEPRECATION")
                startService(intent)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun stopThinkingStatus(): Boolean {
        return try {
            val intent = Intent(this, ThinkingStatusService::class.java).apply {
                action = ThinkingStatusService.ACTION_STOP
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                @Suppress("DEPRECATION")
                startService(intent)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openAssistantSettings(): Boolean {
        val candidates = listOf(
            Intent(Settings.ACTION_VOICE_INPUT_SETTINGS),
            Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS),
            Intent(Settings.ACTION_SETTINGS),
        )

        for (intent in candidates) {
            if (intent.resolveActivity(packageManager) == null) continue
            try {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(intent)
                return true
            } catch (_: Exception) {
                continue
            }
        }
        return false
    }
}
