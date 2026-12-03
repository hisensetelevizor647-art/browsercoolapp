package com.example.ai_watch

import android.annotation.SuppressLint
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaRecorder
import android.media.audiofx.AcousticEchoCanceler
import android.media.audiofx.NoiseSuppressor
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import io.flutter.plugin.common.EventChannel
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.min
import kotlin.math.sqrt

class LiveAudioEngine(private val context: Context) {
    companion object {
        private const val INPUT_SAMPLE_RATE = 16000
        private const val OUTPUT_SAMPLE_RATE = 24000
        private const val MIC_CHUNK_BYTES = 2048 // 1024 samples * 2 bytes (~64ms)
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val isRunning = AtomicBoolean(false)
    private val isMicMuted = AtomicBoolean(false)
    private val isSpeakerMuted = AtomicBoolean(false)
    private val playbackQueue = LinkedBlockingQueue<ByteArray>(256)

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    private var audioRecord: AudioRecord? = null
    private var audioTrack: AudioTrack? = null
    private var echoCanceler: AcousticEchoCanceler? = null
    private var noiseSuppressor: NoiseSuppressor? = null

    private var captureThread: Thread? = null
    private var playbackThread: Thread? = null

    private var savedAudioMode: Int = AudioManager.MODE_NORMAL
    private var savedSpeakerphoneOn: Boolean = false
    private var hasSavedAudioState: Boolean = false

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
    }

    @SuppressLint("MissingPermission")
    fun start(): Boolean {
        if (isRunning.get()) return true

        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        if (audioManager != null) {
            try {
                savedAudioMode = audioManager.mode
                @Suppress("DEPRECATION")
                savedSpeakerphoneOn = audioManager.isSpeakerphoneOn
                hasSavedAudioState = true

                audioManager.mode = AudioManager.MODE_IN_COMMUNICATION
                val hasExternal = hasExternalAudioRoute(audioManager)
                @Suppress("DEPRECATION")
                audioManager.isSpeakerphoneOn = !hasExternal
            } catch (_: Exception) {
            }
        }

        val minRecBuf = AudioRecord.getMinBufferSize(
            INPUT_SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        val recBufSize = maxOf(minRecBuf, MIC_CHUNK_BYTES * 4)

        val record = try {
            AudioRecord(
                MediaRecorder.AudioSource.VOICE_COMMUNICATION,
                INPUT_SAMPLE_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                recBufSize
            )
        } catch (_: Exception) {
            null
        }

        if (record == null || record.state != AudioRecord.STATE_INITIALIZED) {
            try {
                record?.release()
            } catch (_: Exception) {
            }
            restoreAudioState()
            return false
        }

        if (AcousticEchoCanceler.isAvailable()) {
            try {
                echoCanceler = AcousticEchoCanceler.create(record.audioSessionId)?.apply {
                    enabled = true
                }
            } catch (_: Exception) {
            }
        }
        if (NoiseSuppressor.isAvailable()) {
            try {
                noiseSuppressor = NoiseSuppressor.create(record.audioSessionId)?.apply {
                    enabled = true
                }
            } catch (_: Exception) {
            }
        }

        val minPlayBuf = AudioTrack.getMinBufferSize(
            OUTPUT_SAMPLE_RATE,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        val playBufSize = maxOf(minPlayBuf, 4096 * 2)

        val track = try {
            AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build()
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(OUTPUT_SAMPLE_RATE)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build()
                )
                .setBufferSizeInBytes(playBufSize)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()
        } catch (_: Exception) {
            null
        }

        if (track == null || track.state != AudioTrack.STATE_INITIALIZED) {
            try {
                track?.release()
            } catch (_: Exception) {
            }
            try {
                echoCanceler?.release()
                noiseSuppressor?.release()
                record.release()
            } catch (_: Exception) {
            }
            echoCanceler = null
            noiseSuppressor = null
            restoreAudioState()
            return false
        }

        audioRecord = record
        audioTrack = track
        playbackQueue.clear()
        isRunning.set(true)

        try {
            record.startRecording()
            track.play()
        } catch (_: Exception) {
            stop()
            return false
        }

        captureThread = Thread({
            Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO)
            val buffer = ByteArray(MIC_CHUNK_BYTES)
            while (isRunning.get()) {
                val readBytes = try {
                    record.read(buffer, 0, buffer.size)
                } catch (_: Exception) {
                    -1
                }
                if (readBytes > 0) {
                    if (isMicMuted.get()) {
                        emitEvent(
                            mapOf(
                                "type" to "mic",
                                "pcm" to ByteArray(0),
                                "level" to 0.0
                            )
                        )
                    } else {
                        val copy = buffer.copyOf(readBytes)
                        val level = computeRmsLevel(copy, readBytes)
                        emitEvent(
                            mapOf(
                                "type" to "mic",
                                "pcm" to copy,
                                "level" to level
                            )
                        )
                    }
                }
            }
        }, "LiveAudioCapture").apply { start() }

        playbackThread = Thread({
            Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO)
            var lastEmitMs = 0L
            while (isRunning.get()) {
                val chunk = try {
                    playbackQueue.poll(50, TimeUnit.MILLISECONDS)
                } catch (_: InterruptedException) {
                    null
                }
                val now = System.currentTimeMillis()
                if (chunk != null && !isSpeakerMuted.get()) {
                    try {
                        track.write(chunk, 0, chunk.size)
                    } catch (_: Exception) {
                    }
                    if (now - lastEmitMs >= 30L) {
                        lastEmitMs = now
                        val level = computeRmsLevel(chunk, chunk.size)
                        emitEvent(
                            mapOf(
                                "type" to "playback",
                                "level" to level,
                                "isPlaying" to true
                            )
                        )
                    }
                } else if (now - lastEmitMs >= 120L && playbackQueue.isEmpty()) {
                    lastEmitMs = now
                    emitEvent(
                        mapOf(
                            "type" to "playback",
                            "level" to 0.0,
                            "isPlaying" to false
                        )
                    )
                }
            }
        }, "LiveAudioPlayback").apply { start() }

        return true
    }

    fun playPcmChunk(bytes: ByteArray) {
        if (!isRunning.get() || isSpeakerMuted.get() || bytes.isEmpty()) return
        if (playbackQueue.remainingCapacity() == 0) {
            playbackQueue.poll()
        }
        playbackQueue.offer(bytes)
    }

    fun interruptPlayback() {
        playbackQueue.clear()
        val track = audioTrack ?: return
        try {
            track.pause()
            track.flush()
            if (isRunning.get()) {
                track.play()
            }
        } catch (_: Exception) {
        }
        emitEvent(
            mapOf(
                "type" to "playback",
                "level" to 0.0,
                "isPlaying" to false
            )
        )
    }

    fun setMicMuted(muted: Boolean) {
        isMicMuted.set(muted)
    }

    fun setSpeakerMuted(muted: Boolean) {
        isSpeakerMuted.set(muted)
        if (muted) {
            interruptPlayback()
        }
    }

    fun stop() {
        if (!isRunning.getAndSet(false)) {
            restoreAudioState()
            return
        }

        playbackQueue.clear()

        try {
            captureThread?.join(250)
        } catch (_: Exception) {
        }
        try {
            playbackThread?.join(250)
        } catch (_: Exception) {
        }
        captureThread = null
        playbackThread = null

        try {
            audioRecord?.stop()
        } catch (_: Exception) {
        }
        try {
            echoCanceler?.release()
        } catch (_: Exception) {
        }
        try {
            noiseSuppressor?.release()
        } catch (_: Exception) {
        }
        try {
            audioRecord?.release()
        } catch (_: Exception) {
        }
        echoCanceler = null
        noiseSuppressor = null
        audioRecord = null

        try {
            audioTrack?.pause()
            audioTrack?.flush()
            audioTrack?.stop()
        } catch (_: Exception) {
        }
        try {
            audioTrack?.release()
        } catch (_: Exception) {
        }
        audioTrack = null

        restoreAudioState()
    }

    fun release() {
        stop()
        eventSink = null
    }

    private fun restoreAudioState() {
        if (!hasSavedAudioState) return
        hasSavedAudioState = false
        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        try {
            audioManager.mode = savedAudioMode
            @Suppress("DEPRECATION")
            audioManager.isSpeakerphoneOn = savedSpeakerphoneOn
        } catch (_: Exception) {
        }
    }

    private fun hasExternalAudioRoute(audioManager: AudioManager): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val devices = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            for (d in devices) {
                when (d.type) {
                    AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
                    AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
                    AudioDeviceInfo.TYPE_WIRED_HEADSET,
                    AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
                    AudioDeviceInfo.TYPE_USB_HEADSET -> return true
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && d.type == AudioDeviceInfo.TYPE_BLE_HEADSET) {
                    return true
                }
            }
        }
        return false
    }

    private fun computeRmsLevel(bytes: ByteArray, length: Int): Double {
        val sampleCount = length / 2
        if (sampleCount <= 0) return 0.0
        var sumSq = 0.0
        var i = 0
        while (i + 1 < length) {
            val low = bytes[i].toInt() and 0xFF
            val high = bytes[i + 1].toInt()
            val sample = (high shl 8) or low
            val norm = sample / 32768.0
            sumSq += norm * norm
            i += 2
        }
        val rms = sqrt(sumSq / sampleCount)
        return min(1.0, rms * 3.8)
    }

    private fun emitEvent(payload: Map<String, Any>) {
        if (eventSink == null) return
        mainHandler.post {
            try {
                eventSink?.success(payload)
            } catch (_: Exception) {
            }
        }
    }
}
