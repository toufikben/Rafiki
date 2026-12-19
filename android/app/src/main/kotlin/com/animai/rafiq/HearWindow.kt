package com.animai.rafiq

import android.content.Context
import android.content.Intent
import android.media.AudioFormat
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit

/**
 * One short listening window for the pet, fed from the app's own microphone.
 *
 * Android lets one app capture at a time, and the system recogniser runs in
 * another app: while [CallListener] records, a normal recogniser hears
 * silence. Since Android 13 a recogniser can take its audio from a pipe
 * instead (EXTRA_AUDIO_SOURCE), so the app keeps its microphone and writes
 * into the pipe: first the last second or so of audio (the words spoken
 * before the window opened: "Rafiq…"), then everything live.
 *
 * A recogniser that ignores the pipe never reads it; the pipe fills, writes
 * back up, and the window reports "unsupported" so Flutter falls back to
 * handing over the microphone.
 *
 * Calls Flutter on [channel]: partial(text), final(text), error(code),
 * unsupported, end.
 */
class HearWindow(private val context: Context, private val channel: MethodChannel) {
    private val main = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var source: CallListener? = null
    private var writer: Thread? = null
    private var queue = LinkedBlockingQueue<ByteArray>()
    @Volatile private var open = false
    private var session = 0
    private var readEnd: ParcelFileDescriptor? = null

    fun start(listener: CallListener, locale: String, seconds: Int, also: List<String> = emptyList()): Boolean {
        if (Build.VERSION.SDK_INT < 33 || !SpeechRecognizer.isRecognitionAvailable(context)) return false
        stop(notify = false)
        val pipe = try {
            ParcelFileDescriptor.createPipe()
        } catch (e: Exception) {
            return false
        }
        val id = ++session
        readEnd = pipe[0]
        val q = LinkedBlockingQueue<ByteArray>()
        queue = q
        open = true
        source = listener
        q.add(listener.preroll(1.3))
        listener.tap = { bytes -> if (open) q.offer(bytes) }
        writer = Thread({
            try {
                ParcelFileDescriptor.AutoCloseOutputStream(pipe[1]).use { out ->
                    while (open) {
                        val b = q.poll(200, TimeUnit.MILLISECONDS) ?: continue
                        out.write(b)
                    }
                }
            } catch (_: Exception) {
                // The recogniser closed its end: the window is over.
            }
        }, "rafiq-hear").also { it.start() }

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
            if (also.isNotEmpty()) {
                // Google's recogniser listens for these too (the extra
                // Gboard uses for bilingual typing); others ignore it.
                putExtra("android.speech.extra.EXTRA_ADDITIONAL_LANGUAGES", also.toTypedArray())
            }
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, context.packageName)
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, pipe[0])
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
            putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, 16000)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 1500L)
        }
        val r = try {
            SpeechRecognizer.createSpeechRecognizer(context)
        } catch (e: Exception) {
            stop(notify = false)
            return false
        }
        recognizer = r
        r.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onEvent(eventType: Int, params: Bundle?) {}

            override fun onPartialResults(partialResults: Bundle?) {
                if (id != session) return
                val text = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()
                if (!text.isNullOrBlank()) channel.invokeMethod("partial", text)
            }

            override fun onResults(results: Bundle?) {
                if (id != session) return
                val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull() ?: ""
                channel.invokeMethod("final", text)
                stop(notify = true)
            }

            override fun onError(error: Int) {
                if (id != session) return
                channel.invokeMethod("error", error)
                stop(notify = true)
            }
        })
        // `startListening` throws when the recogniser is busy, the audio
        // source is refused, or the service was unbound while the pipe was
        // being built. Left uncaught it crashed the caller's start path with
        // no answer on the channel, so the Dart side waited forever.
        try {
            r.startListening(intent)
        } catch (e: Exception) {
            stop(notify = false)
            return false
        }
        watch(id)
        main.postDelayed({ if (id == session && open) recognizer?.stopListening() }, seconds * 1000L)
        return true
    }

    /// A recogniser that reads the pipe keeps the queue short; one that
    /// ignores it lets it grow (the pipe holds ~2 s, then writes block).
    private fun watch(id: Int) {
        main.postDelayed({
            if (id != session || !open) return@postDelayed
            if (queue.size > 40) {
                channel.invokeMethod("unsupported", null)
                stop(notify = true)
            } else {
                watch(id)
            }
        }, 500)
    }

    fun stop(notify: Boolean = true) {
        val wasOpen = open
        open = false
        session++
        source?.tap = null
        source = null
        writer?.interrupt()
        writer = null
        recognizer?.let {
            try { it.cancel() } catch (_: Exception) {}
            try { it.destroy() } catch (_: Exception) {}
        }
        recognizer = null
        try { readEnd?.close() } catch (_: Exception) {}
        readEnd = null
        queue.clear()
        if (notify && wasOpen) channel.invokeMethod("end", null)
    }
}
