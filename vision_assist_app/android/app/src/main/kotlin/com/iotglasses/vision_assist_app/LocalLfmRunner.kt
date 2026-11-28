package com.iotglasses.vision_assist_app

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Content
import com.google.ai.edge.litertlm.Contents
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL

class LocalLfmRunner(private val context: Context) {
    companion object {
        const val MODEL_FILENAME = "LFM2.5-VL-450M_int4.litertlm"
        const val MODEL_URL =
            "https://huggingface.co/litert-community/LFM2.5-VL-450M/resolve/main/LFM2.5-VL-450M_int4.litertlm"
        private const val MIN_VALID_BYTES = 350L * 1024L * 1024L // ~406.9 MB
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val engineMutex = Mutex()
    private var engine: Engine? = null
    @Volatile
    private var isDownloading = false

    private fun modelFile(): File = File(context.filesDir, MODEL_FILENAME)

    fun isModelReady(): Boolean {
        val f = modelFile()
        return f.exists() && f.length() >= MIN_VALID_BYTES
    }

    fun getModelSizeMb(): Double {
        val f = modelFile()
        return if (f.exists()) f.length() / (1024.0 * 1024.0) else 0.0
    }

    fun downloadModel(
        onProgress: (Int) -> Unit,
        onComplete: (Boolean, String) -> Unit
    ) {
        if (isModelReady()) {
            mainHandler.post {
                onProgress(100)
                onComplete(true, "Model already downloaded")
            }
            return
        }
        if (isDownloading) {
            mainHandler.post { onComplete(false, "Download already in progress") }
            return
        }
        isDownloading = true

        scope.launch {
            val target = modelFile()
            val tmp = File(context.filesDir, "$MODEL_FILENAME.tmp")
            var conn: HttpURLConnection? = null
            try {
                if (tmp.exists()) tmp.delete()
                var currentUrl = MODEL_URL
                var redirects = 0
                while (redirects < 6) {
                    conn = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                        instanceFollowRedirects = false
                        connectTimeout = 20_000
                        readTimeout = 30_000
                        requestMethod = "GET"
                    }
                    val code = conn.responseCode
                    if (code in 300..399) {
                        val loc = conn.getHeaderField("Location")
                        conn.disconnect()
                        if (loc.isNullOrEmpty()) throw IllegalStateException("Empty redirect")
                        currentUrl = loc
                        redirects++
                    } else {
                        break
                    }
                }

                val activeConn = conn ?: throw IllegalStateException("No connection")
                val code = activeConn.responseCode
                if (code !in 200..299) {
                    throw IllegalStateException("HTTP $code downloading model")
                }

                val totalBytes = activeConn.contentLengthLong.takeIf { it > 0 } ?: (406_900_000L)
                var downloaded = 0L
                var lastPct = -1

                activeConn.inputStream.use { input ->
                    FileOutputStream(tmp).use { output ->
                        val buffer = ByteArray(64 * 1024)
                        while (true) {
                            val read = input.read(buffer)
                            if (read <= 0) break
                            output.write(buffer, 0, read)
                            downloaded += read
                            val pct = ((downloaded * 100) / totalBytes).toInt().coerceIn(0, 99)
                            if (pct != lastPct) {
                                lastPct = pct
                                mainHandler.post { onProgress(pct) }
                            }
                        }
                        output.flush()
                    }
                }

                if (target.exists()) target.delete()
                if (!tmp.renameTo(target)) {
                    throw IllegalStateException("Failed to finalize model file")
                }

                mainHandler.post {
                    onProgress(100)
                    onComplete(true, "Downloaded (${(target.length() / (1024 * 1024))} MB)")
                }
            } catch (e: Exception) {
                if (tmp.exists()) tmp.delete()
                mainHandler.post { onComplete(false, e.message ?: "Download failed") }
            } finally {
                conn?.disconnect()
                isDownloading = false
            }
        }
    }

    fun describeImage(
        jpegBytes: ByteArray,
        prompt: String,
        onResult: (Boolean, String, Long) -> Unit
    ) {
        if (!isModelReady()) {
            mainHandler.post { onResult(false, "Offline model not downloaded yet.", 0L) }
            return
        }

        scope.launch {
            val startMs = System.currentTimeMillis()
            try {
                val activeEngine = engineMutex.withLock {
                    if (engine == null) {
                        val path = modelFile().absolutePath
                        val created = try {
                            val gpuCfg = EngineConfig(
                                modelPath = path,
                                backend = Backend.CPU(),
                                visionBackend = Backend.GPU()
                            )
                            Engine(gpuCfg).also { it.initialize() }
                        } catch (_: Exception) {
                            val cpuCfg = EngineConfig(
                                modelPath = path,
                                backend = Backend.CPU(),
                                visionBackend = Backend.CPU()
                            )
                            Engine(cpuCfg).also { it.initialize() }
                        }
                        engine = created
                    }
                    engine!!
                }

                val sb = StringBuilder()
                activeEngine.createConversation().use { conversation ->
                    val contents = Contents.of(
                        Content.ImageBytes(jpegBytes),
                        Content.Text(prompt)
                    )
                    conversation.sendMessageAsync(contents).collect { msg ->
                        val chunk = msg.contents.contents
                            .filterIsInstance<Content.Text>()
                            .joinToString("") { it.text }
                        sb.append(chunk)
                    }
                }

                val elapsed = System.currentTimeMillis() - startMs
                val text = sb.toString().trim()
                mainHandler.post {
                    if (text.isNotEmpty()) {
                        onResult(true, text, elapsed)
                    } else {
                        onResult(false, "Local model returned empty text.", elapsed)
                    }
                }
            } catch (e: Exception) {
                val elapsed = System.currentTimeMillis() - startMs
                mainHandler.post {
                    onResult(false, "Local model error: ${e.message}", elapsed)
                }
            }
        }
    }

    fun close() {
        try {
            engine?.close()
        } catch (_: Exception) {
        }
        engine = null
    }
}
