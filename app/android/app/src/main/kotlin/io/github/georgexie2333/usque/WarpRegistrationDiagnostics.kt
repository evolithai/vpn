package io.github.georgexie2333.usque

import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.time.Instant
import java.util.ArrayDeque

/**
 * Structured, secret-free diagnostic logging and error taxonomy for
 * Consumer WARP account registration and persistence.
 */
internal object WarpRegistrationDiagnostics {
    enum class ErrorCategory {
        NETWORK_UNAVAILABLE,
        DNS_FAILURE,
        TLS_FAILURE,
        HTTP_TIMEOUT,
        HTTP_ERROR,
        RATE_LIMITED,
        REGISTRATION_REJECTED,
        INVALID_RESPONSE,
        JSON_PARSE_FAILURE,
        KEY_GENERATION_FAILURE,
        KEY_STORAGE_FAILURE,
        ACCOUNT_PERSISTENCE_FAILURE,
        MASQUE_CONFIG_FAILURE,
        UNKNOWN_REGISTRATION_ERROR,
    }

    enum class Event {
        WARP_ACCOUNT_SETUP_STARTED,
        WARP_ACCOUNT_LOOKUP_STARTED,
        WARP_ACCOUNT_FOUND,
        WARP_ACCOUNT_NOT_FOUND,
        WARP_PENDING_SETUP_FOUND,
        WARP_REGISTRATION_STARTED,
        WARP_KEY_GENERATION_STARTED,
        WARP_KEY_GENERATION_SUCCESS,
        WARP_API_REQUEST_STARTED,
        WARP_API_RESPONSE_RECEIVED,
        WARP_REGISTRATION_SUCCESS,
        WARP_REGISTRATION_FAILED,
        WARP_CREDENTIAL_STORAGE_STARTED,
        WARP_CREDENTIAL_STORAGE_SUCCESS,
        WARP_CREDENTIAL_STORAGE_FAILED,
        WARP_ACCOUNT_PERSISTED,
        WARP_ACCOUNT_RESTORED,
        WARP_CONFIG_BUILD_STARTED,
        WARP_CONFIG_BUILD_SUCCESS,
        WARP_ACCOUNT_SETUP_COMPLETED,
        WARP_ACCOUNT_SETUP_FAILED,
    }

    private const val MAX_MEMORY_EVENTS = 200
    private const val MAX_LOG_BYTES = 256 * 1024L

    private val lock = Any()
    private val recentEvents = ArrayDeque<JSONObject>(MAX_MEMORY_EVENTS)
    @Volatile
    private var logFile: File? = null

    fun configure(directory: File) {
        synchronized(lock) {
            if (!directory.exists()) {
                directory.mkdirs()
            }
            logFile = File(directory, "warp_registration.jsonl")
        }
    }

    fun redactInstallationId(rawId: String?): String {
        val value = rawId?.trim().orEmpty()
        if (value.isEmpty()) return "<none>"
        if (value.length <= 8) return "***"
        return "${value.take(4)}...${value.takeLast(4)}"
    }

    fun record(
        event: Event,
        operationId: String? = null,
        installationId: String? = null,
        httpStatus: Int? = null,
        errorCode: String? = null,
        errorCategory: ErrorCategory? = null,
        durationMs: Long? = null,
        retryCount: Int = 0,
        registrationPhase: String,
        detail: String? = null,
    ) {
        val entry =
            JSONObject()
                .put("timestamp", Instant.now().toString())
                .put("event", event.name)
                .put("operation_id", operationId.orEmpty())
                .put("installation_id", redactInstallationId(installationId))
                .put("http_status", httpStatus ?: JSONObject.NULL)
                .put("error_code", errorCode ?: JSONObject.NULL)
                .put("error_category", errorCategory?.name ?: JSONObject.NULL)
                .put("duration_ms", durationMs ?: JSONObject.NULL)
                .put("retry_count", retryCount.coerceAtLeast(0))
                .put("registration_phase", registrationPhase)
        if (!detail.isNullOrBlank()) {
            entry.put("detail", sanitizeDetail(detail))
        }
        val line = entry.toString()
        synchronized(lock) {
            if (recentEvents.size >= MAX_MEMORY_EVENTS) {
                recentEvents.removeFirst()
            }
            recentEvents.addLast(entry)
            val file = logFile
            if (file != null) {
                runCatching {
                    if (file.exists() && file.length() > MAX_LOG_BYTES) {
                        val backup = File(file.parentFile, "warp_registration.1.jsonl")
                        if (backup.exists()) backup.delete()
                        file.renameTo(backup)
                    }
                    FileOutputStream(file, true).use { out ->
                        out.write((line + "\n").toByteArray(Charsets.UTF_8))
                    }
                }
            }
        }
    }

    fun snapshotJsonLines(): String =
        synchronized(lock) {
            recentEvents.joinToString(separator = "\n") { it.toString() }
        }

    fun snapshotList(): List<Map<String, Any?>> =
        synchronized(lock) {
            recentEvents.map { obj ->
                val map = LinkedHashMap<String, Any?>()
                val keys = obj.keys()
                while (keys.hasNext()) {
                    val k = keys.next()
                    val v = obj.get(k)
                    map[k] = if (v == JSONObject.NULL) null else v
                }
                map
            }
        }

    fun clear() {
        synchronized(lock) {
            recentEvents.clear()
            logFile?.let { file ->
                runCatching { file.delete() }
                runCatching { File(file.parentFile, "warp_registration.1.jsonl").delete() }
            }
        }
    }

    private fun sanitizeDetail(raw: String): String {
        // Strip any accidental key/token-like base64/PEM/bearer substrings
        return raw
            .replace(Regex("Bearer\\s+[A-Za-z0-9._-]+", RegexOption.IGNORE_CASE), "Bearer <redacted>")
            .replace(Regex("-----BEGIN [A-Z ]+-----[\\s\\S]*?-----END [A-Z ]+-----"), "<redacted-pem>")
            .take(240)
    }
}
