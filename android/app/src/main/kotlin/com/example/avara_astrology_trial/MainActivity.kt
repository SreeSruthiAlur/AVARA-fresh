package com.example.avara_astrology_trial

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.MediaPlayer
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.sin

class MainActivity : FlutterActivity() {
    private val channelName = "com.avara/audio"
    private var channel: MethodChannel? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    private var activePlayer: MediaPlayer? = null
    private var prefetchedPlayer: MediaPlayer? = null
    private var prefetchedReady: Boolean = false
    private var prefetchedIndex: Int = -1
    private var playbackToken: Int = 0

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "playAssetAudio" -> {
                    val assetPath = call.argument<String>("assetPath")
                    if (assetPath.isNullOrBlank()) {
                        result.error("INVALID_ARG", "assetPath is required", null)
                    } else {
                        playAssetAudio(assetPath)
                        result.success(true)
                    }
                }
                "playUrlQueue" -> {
                    val urls = call.argument<List<String>>("urls")
                    val fallbackText = call.argument<String>("fallbackText") ?: ""
                    val langCode = call.argument<String>("langCode") ?: "en"
                    if (urls.isNullOrEmpty()) {
                        result.success(false)
                    } else {
                        playUrlQueue(urls, fallbackText, langCode)
                        result.success(true)
                    }
                }
                "playSacredBowl" -> {
                    playHarmonicTone(
                        frequencies = doubleArrayOf(108.0, 216.0, 432.0, 528.0, 864.0),
                        durationSec = 2.4,
                        baseVolume = 0.22
                    )
                    result.success(true)
                }
                "playTempleBell" -> {
                    playHarmonicTone(
                        frequencies = doubleArrayOf(1760.0, 3520.0),
                        durationSec = 0.85,
                        baseVolume = 0.28
                    )
                    result.success(true)
                }
                "stopAll" -> {
                    stopPlayback()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun stopPlayback() {
        playbackToken++
        try {
            activePlayer?.setOnCompletionListener(null)
            activePlayer?.setOnErrorListener(null)
            activePlayer?.stop()
        } catch (_: Exception) {
        }
        try {
            activePlayer?.release()
        } catch (_: Exception) {
        }
        activePlayer = null

        try {
            prefetchedPlayer?.release()
        } catch (_: Exception) {
        }
        prefetchedPlayer = null
        prefetchedReady = false
        prefetchedIndex = -1
    }

    private fun playAssetAudio(assetPath: String) {
        stopPlayback()
        val token = playbackToken
        try {
            val loader = FlutterInjector.instance().flutterLoader()
            val lookupKey = loader.getLookupKeyForAsset(assetPath)
            val afd = assets.openFd(lookupKey)
            val player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                setOnCompletionListener {
                    if (token == playbackToken) {
                        mainHandler.post { channel?.invokeMethod("onPlaybackCompleted", null) }
                    }
                    stopPlayback()
                }
                setOnErrorListener { _, what, extra ->
                    if (token == playbackToken) {
                        mainHandler.post {
                            channel?.invokeMethod("onPlaybackCompleted", null)
                        }
                    }
                    stopPlayback()
                    true
                }
                prepare()
                start()
            }
            afd.close()
            activePlayer = player
        } catch (e: Exception) {
            mainHandler.post {
                channel?.invokeMethod(
                    "onAssetAudioError",
                    mapOf("error" to (e.message ?: "Unknown asset audio error"), "assetPath" to assetPath)
                )
            }
        }
    }

    private fun playUrlQueue(urls: List<String>, fallbackText: String, langCode: String) {
        stopPlayback()
        val token = playbackToken
        playUrlAt(urls, 0, token, fallbackText, langCode)
    }

    private fun prepareUrlPlayer(url: String): MediaPlayer {
        return MediaPlayer().apply {
            setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            setDataSource(url)
        }
    }

    private fun playUrlAt(
        urls: List<String>,
        index: Int,
        token: Int,
        fallbackText: String,
        langCode: String
    ) {
        if (token != playbackToken || index >= urls.size) {
            if (token == playbackToken) {
                mainHandler.post { channel?.invokeMethod("onPlaybackCompleted", null) }
            }
            activePlayer = null
            return
        }

        try {
            val usePrefetched = (prefetchedPlayer != null && prefetchedIndex == index)
            val player = if (usePrefetched) prefetchedPlayer!! else prepareUrlPlayer(urls[index])
            val wasReady = usePrefetched && prefetchedReady
            prefetchedPlayer = null
            prefetchedReady = false
            prefetchedIndex = -1
            activePlayer = player

            var startedNextPrefetch = false
            val maybePrefetchNext = {
                if (!startedNextPrefetch && token == playbackToken && index + 1 < urls.size) {
                    startedNextPrefetch = true
                    val nextIndex = index + 1
                    try {
                        val next = prepareUrlPlayer(urls[nextIndex])
                        prefetchedPlayer = next
                        prefetchedIndex = nextIndex
                        prefetchedReady = false
                        next.setOnPreparedListener {
                            if (token == playbackToken && prefetchedIndex == nextIndex) {
                                prefetchedReady = true
                            }
                        }
                        next.setOnErrorListener { mp, _, _ ->
                            try {
                                mp.release()
                            } catch (_: Exception) {
                            }
                            if (prefetchedPlayer === mp) {
                                prefetchedPlayer = null
                                prefetchedIndex = -1
                                prefetchedReady = false
                            }
                            true
                        }
                        next.prepareAsync()
                    } catch (_: Exception) {
                        prefetchedPlayer = null
                        prefetchedIndex = -1
                        prefetchedReady = false
                    }
                }
            }

            player.setOnCompletionListener {
                try {
                    it.release()
                } catch (_: Exception) {
                }
                if (activePlayer === it) activePlayer = null
                if (token == playbackToken) {
                    playUrlAt(urls, index + 1, token, fallbackText, langCode)
                }
            }

            player.setOnErrorListener { mp, _, _ ->
                try {
                    mp.release()
                } catch (_: Exception) {
                }
                if (activePlayer === mp) activePlayer = null
                if (token == playbackToken) {
                    stopPlayback()
                    mainHandler.post {
                        channel?.invokeMethod(
                            "onDynamicTtsError",
                            mapOf("text" to fallbackText, "langCode" to langCode)
                        )
                    }
                }
                true
            }

            if (wasReady) {
                player.start()
                maybePrefetchNext()
            } else {
                player.setOnPreparedListener { mp ->
                    if (token != playbackToken) {
                        try {
                            mp.release()
                        } catch (_: Exception) {
                        }
                        return@setOnPreparedListener
                    }
                    mp.start()
                    maybePrefetchNext()
                }
                if (!usePrefetched) {
                    player.prepareAsync()
                }
            }
        } catch (_: Exception) {
            if (token == playbackToken) {
                stopPlayback()
                mainHandler.post {
                    channel?.invokeMethod(
                        "onDynamicTtsError",
                        mapOf("text" to fallbackText, "langCode" to langCode)
                    )
                }
            }
        }
    }

    private fun playHarmonicTone(frequencies: DoubleArray, durationSec: Double, baseVolume: Double) {
        thread(isDaemon = true) {
            try {
                val sampleRate = 22050
                val numSamples = (sampleRate * durationSec).toInt()
                val buffer = ShortArray(numSamples)
                for (i in 0 until numSamples) {
                    val t = i.toDouble() / sampleRate
                    val attack = if (t < 0.04) t / 0.04 else 1.0
                    val decay = exp(-3.5 * t / durationSec)
                    var sample = 0.0
                    for (idx in frequencies.indices) {
                        val amp = baseVolume / (idx + 1)
                        sample += amp * sin(2.0 * PI * frequencies[idx] * t)
                    }
                    val valInt = (sample * attack * decay * Short.MAX_VALUE).toInt()
                        .coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt())
                    buffer[i] = valInt.toShort()
                }

                val track = AudioTrack(
                    AudioManager.STREAM_MUSIC,
                    sampleRate,
                    AudioFormat.CHANNEL_OUT_MONO,
                    AudioFormat.ENCODING_PCM_16BIT,
                    buffer.size * 2,
                    AudioTrack.MODE_STATIC
                )
                track.write(buffer, 0, buffer.size)
                track.play()
                Thread.sleep((durationSec * 1000).toLong() + 150L)
                track.release()
            } catch (_: Exception) {
            }
        }
    }

    override fun onDestroy() {
        stopPlayback()
        super.onDestroy()
    }
}
