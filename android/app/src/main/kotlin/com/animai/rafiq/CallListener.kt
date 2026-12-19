package com.animai.rafiq

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.sin
import kotlin.math.sqrt
import java.util.concurrent.atomic.AtomicBoolean

/**
 * The pet's ears for sounds that are not words: whistles and claps.
 *
 * Reads the microphone itself (16 kHz mono, no system recogniser, no beep,
 * nothing leaves the phone) and sends a few numbers per 32 ms hop to
 * Flutter, where [CallInterpreter] decides what was heard:
 *
 *  - `r`  loudness (RMS, 0..1)
 *  - `hz` the strongest pitch between 500 and 4000 Hz
 *  - `t`  tonality: share of the 300–5000 Hz energy in that one peak
 *         (a whistle is almost a pure tone, speech and noise are not)
 *  - `f`  spectral flatness, 0..1 (a clap is a broadband burst, near 1)
 *
 * Runs only while Flutter listens to the channel.
 */
class CallListener(
    private val context: Context,
    private val events: EventChannel.EventSink,
) {
    private val main = Handler(Looper.getMainLooper())
    @Volatile private var running = false
    private var thread: Thread? = null

    /// Frames go to Flutter in small batches (about ten posts a second), and
    /// never pile up on a busy main thread: while one batch waits, new frames
    /// collect, and beyond a second's worth the oldest are dropped.
    private val batch = ArrayList<Map<String, Double>>()
    private val posting = AtomicBoolean(false)

    /// The last 1.5 s of raw audio (16-bit little-endian), so a recogniser
    /// opened when a voice is noticed still gets the words already spoken.
    // Literal: [rate] is declared further down, so not yet set here.
    private val ring = ByteArray(16000 * 2 * 3 / 2)
    private var ringPos = 0
    private var ringFilled = 0

    /// Receives every chunk of raw audio while set (see [HearWindow]).
    @Volatile var tap: ((ByteArray) -> Unit)? = null

    /// The last [seconds] of audio, oldest first.
    fun preroll(seconds: Double): ByteArray = synchronized(ring) {
        val want = minOf(ringFilled, (rate * 2 * seconds).toInt() and 1.inv())
        val out = ByteArray(want)
        val start = (ringPos - want + ring.size) % ring.size
        for (i in 0 until want) out[i] = ring[(start + i) % ring.size]
        out
    }

    private val rate = 16000
    private val n = 1024
    private val hop = 512
    private val window = DoubleArray(n) { 0.5 - 0.5 * cos(2 * PI * it / (n - 1)) }

    private fun emitError(message: String, detail: String?) {
        main.post {
            try {
                events.error(message, detail, null)
            } catch (_: Exception) {
                // Activity already detached.
            }
        }
    }

    fun start() {
        if (running) return
        if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            emitError("permission", "RECORD_AUDIO not granted")
            return
        }
        running = true
        thread = Thread({ loop() }, "rafiq-call").also {
            it.priority = Thread.NORM_PRIORITY - 1
            it.start()
        }
    }

    fun stop() {
        running = false
        thread?.join(300)
        thread = null
    }

    private fun loop() {
        val minBuf = AudioRecord.getMinBufferSize(
            rate, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT,
        )
        val record = try {
            @Suppress("MissingPermission")
            AudioRecord(
                MediaRecorder.AudioSource.MIC, rate, AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT, max(minBuf, n * 4),
            )
        } catch (e: Exception) {
            emitError("mic", e.message)
            running = false
            return
        }
        if (record.state != AudioRecord.STATE_INITIALIZED) {
            record.release()
            emitError("mic", "AudioRecord not initialised")
            running = false
            return
        }
        val frame = ShortArray(n)
        val chunk = ShortArray(hop)
        val re = DoubleArray(n)
        val im = DoubleArray(n)
        var filled = 0
        try {
            record.startRecording()
            while (running) {
                val got = record.read(chunk, 0, hop, AudioRecord.READ_BLOCKING)
                if (got <= 0) {
                    // Never spin: an error or a silenced mic returns at once.
                    Thread.sleep(30)
                    continue
                }
                val bytes = ByteArray(got * 2)
                for (i in 0 until got) {
                    val v = chunk[i].toInt()
                    bytes[i * 2] = (v and 0xFF).toByte()
                    bytes[i * 2 + 1] = ((v shr 8) and 0xFF).toByte()
                }
                synchronized(ring) {
                    for (b in bytes) {
                        ring[ringPos] = b
                        ringPos = (ringPos + 1) % ring.size
                    }
                    ringFilled = minOf(ring.size, ringFilled + bytes.size)
                }
                tap?.invoke(bytes)
                // Slide: keep the last n samples.
                if (filled < n) {
                    val take = minOf(got, n - filled)
                    System.arraycopy(chunk, 0, frame, filled, take)
                    filled += take
                    if (filled < n) continue
                } else {
                    System.arraycopy(frame, got, frame, 0, n - got)
                    System.arraycopy(chunk, 0, frame, n - got, got)
                }
                val features = analyse(frame, re, im)
                synchronized(batch) {
                    batch.add(features)
                    while (batch.size > 32) batch.removeAt(0)
                    if (batch.size >= 3 && posting.compareAndSet(false, true)) {
                        val out = ArrayList(batch)
                        batch.clear()
                        main.post {
                            try {
                                if (running) events.success(out)
                            } catch (_: Exception) {
                                // Detached channel: drop the batch.
                            } finally {
                                posting.set(false)
                            }
                        }
                    }
                }
            }
        } catch (e: Exception) {
            emitError("mic", e.message)
        } finally {
            // Audio already captured when `running` flipped false is still in
            // the reader's hands: two frames of words (about 30 ms) were being
            // thrown away on every stop, which clipped the end of the phrase
            // that just triggered the wake word. Drained before stop(), since
            // stop() lets the buffer go.
            try {
                while (true) {
                    val got = record.read(chunk, 0, hop, AudioRecord.READ_NON_BLOCKING)
                    if (got <= 0) break
                    val bytes = ByteArray(got * 2)
                    for (i in 0 until got) {
                        val v = chunk[i].toInt()
                        bytes[i * 2] = (v and 0xFF).toByte()
                        bytes[i * 2 + 1] = ((v shr 8) and 0xFF).toByte()
                    }
                    synchronized(ring) {
                        for (b in bytes) {
                            ring[ringPos] = b
                            ringPos = (ringPos + 1) % ring.size
                        }
                        ringFilled = minOf(ring.size, ringFilled + bytes.size)
                    }
                    tap?.invoke(bytes)
                }
            } catch (_: Exception) {
            }
            try { record.stop() } catch (_: Exception) {}
            record.release()
        }
    }

    private fun analyse(frame: ShortArray, re: DoubleArray, im: DoubleArray): Map<String, Double> {
        var sum = 0.0
        for (i in 0 until n) {
            val s = frame[i] / 32768.0
            sum += s * s
            re[i] = s * window[i]
            im[i] = 0.0
        }
        val rms = sqrt(sum / n)
        fft(re, im)
        val binHz = rate.toDouble() / n
        val lo = (300 / binHz).toInt()
        val hi = (5000 / binHz).toInt()
        val pLo = (500 / binHz).toInt()
        val pHi = (4000 / binHz).toInt()
        var total = 0.0
        var logSum = 0.0
        var peak = pLo
        var peakPow = 0.0
        val pow = DoubleArray(hi + 3)
        for (k in lo..hi + 2) {
            pow[k] = re[k] * re[k] + im[k] * im[k]
        }
        for (k in lo..hi) {
            total += pow[k]
            logSum += ln(pow[k] + 1e-12)
            if (k in pLo..pHi && pow[k] > peakPow) {
                peakPow = pow[k]
                peak = k
            }
        }
        val count = hi - lo + 1
        val flatness = if (total <= 0) 0.0 else exp(logSum / count) / (total / count)
        // The tone's energy spreads over neighbouring bins through the window.
        var around = 0.0
        for (k in peak - 2..peak + 2) around += pow[k]
        val tonality = if (total <= 0) 0.0 else around / total
        // Parabolic interpolation for a finer pitch.
        val a = pow[peak - 1]
        val b = pow[peak]
        val c = pow[peak + 1]
        val denom = a - 2 * b + c
        val shift = if (denom == 0.0) 0.0 else 0.5 * (a - c) / denom
        return mapOf(
            "r" to rms,
            "hz" to (peak + shift.coerceIn(-0.5, 0.5)) * binHz,
            "t" to tonality,
            "f" to flatness.coerceIn(0.0, 1.0),
        )
    }

    /** In-place iterative radix-2 FFT. */
    private fun fft(re: DoubleArray, im: DoubleArray) {
        val size = re.size
        var j = 0
        for (i in 1 until size) {
            var bit = size shr 1
            while (j and bit != 0) {
                j = j xor bit
                bit = bit shr 1
            }
            j = j xor bit
            if (i < j) {
                var t = re[i]; re[i] = re[j]; re[j] = t
                t = im[i]; im[i] = im[j]; im[j] = t
            }
        }
        var len = 2
        while (len <= size) {
            val ang = -2 * PI / len
            val wr = cos(ang)
            val wi = sin(ang)
            var i = 0
            while (i < size) {
                var cr = 1.0
                var ci = 0.0
                for (k in 0 until len / 2) {
                    val ur = re[i + k]
                    val ui = im[i + k]
                    val vr = re[i + k + len / 2] * cr - im[i + k + len / 2] * ci
                    val vi = re[i + k + len / 2] * ci + im[i + k + len / 2] * cr
                    re[i + k] = ur + vr
                    im[i + k] = ui + vi
                    re[i + k + len / 2] = ur - vr
                    im[i + k + len / 2] = ui - vi
                    val nr = cr * wr - ci * wi
                    ci = cr * wi + ci * wr
                    cr = nr
                }
                i += len
            }
            len = len shl 1
        }
    }
}
