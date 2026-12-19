package io.github.georgexie2333.usque

import java.net.ConnectException
import java.net.HttpURLConnection
import java.net.InetAddress
import java.net.NoRouteToHostException
import java.net.SocketTimeoutException
import java.net.URL
import java.net.UnknownHostException
import java.security.GeneralSecurityException
import java.security.KeyStoreException
import java.util.Locale
import javax.net.ssl.HttpsURLConnection
import javax.net.ssl.SSLException
import javax.net.ssl.SSLHandshakeException

/**
 * Classifies Consumer WARP registration errors, normalizes request locale,
 * and performs lightweight DNS/TLS/HTTP diagnostics when native registration fails.
 */
internal object WarpConsumerRegistrationHelper {
    private const val WARP_API_HOST = "api.cloudflareclient.com"
    private const val WARP_API_URL = "https://api.cloudflareclient.com/v0a5641/reg"
    private val LOCALE_PATTERN = Regex("^[a-z]{2}(_[A-Z]{2})?$")

    data class ClassifiedError(
        val category: WarpRegistrationDiagnostics.ErrorCategory,
        val errorCode: String,
        val httpStatus: Int? = null,
        val detail: String? = null,
        val retryable: Boolean = false,
    )

    fun normalizeLocale(rawLocale: String?): String {
        val candidate = rawLocale?.trim()?.replace('-', '_').orEmpty()
        if (LOCALE_PATTERN.matches(candidate)) {
            return candidate
        }
        val parts = candidate.split('_').filter { it.isNotBlank() }
        if (parts.isNotEmpty()) {
            val lang = parts[0].lowercase(Locale.ROOT)
            if (lang.length == 2 && lang.all { it in 'a'..'z' }) {
                val region =
                    parts
                        .lastOrNull()
                        ?.takeIf { it.length == 2 && it.all { ch -> ch.isLetter() } }
                        ?.uppercase(Locale.ROOT)
                return if (region != null) "${lang}_$region" else lang
            }
        }
        return "en_US"
    }

    fun classifyException(
        error: Throwable,
        withLicense: Boolean,
        probeOnNetworkFailure: Boolean = true,
    ): ClassifiedError {
        if (error is InitialIdentityCoordinator.Failure) {
            return ClassifiedError(
                category = categoryForCode(error.code),
                errorCode = error.code,
                detail = error.message,
                retryable = false,
            )
        }
        if (error is KeyStoreException || error is GeneralSecurityException) {
            return ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.KEY_STORAGE_FAILURE,
                errorCode = "KEY_STORAGE_FAILURE",
                detail = error.javaClass.simpleName,
                retryable = false,
            )
        }
        val msg = error.message.orEmpty().trim()
        if (withLicense &&
            (msg == "USQUE_CONSUMER_INVALID_LICENSE_KEY" ||
                msg in setOf("USQUE_CONSUMER_HTTP:400", "USQUE_CONSUMER_HTTP:401", "USQUE_CONSUMER_HTTP:403"))
        ) {
            val status = msg.substringAfter(':', "").toIntOrNull()
            return ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.REGISTRATION_REJECTED,
                errorCode = "INVALID_LICENSE_KEY",
                httpStatus = status,
                detail = msg,
                retryable = false,
            )
        }
        if (msg.startsWith("USQUE_CONSUMER_HTTP:")) {
            val status = msg.substringAfter("USQUE_CONSUMER_HTTP:", "").toIntOrNull()
            return classifyHttpStatus(status, msg)
        }
        return when (msg) {
            "USQUE_CONSUMER_NETWORK" -> {
                if (probeOnNetworkFailure) {
                    probeEndpointNetworkCause()
                } else {
                    ClassifiedError(
                        category = WarpRegistrationDiagnostics.ErrorCategory.NETWORK_UNAVAILABLE,
                        errorCode = "NETWORK_UNAVAILABLE",
                        detail = msg,
                        retryable = true,
                    )
                }
            }

            "USQUE_CONSUMER_INVALID_LOCALE" -> ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.REGISTRATION_REJECTED,
                errorCode = "REGISTRATION_REJECTED",
                detail = msg,
                retryable = false,
            )

            "USQUE_CONSUMER_IDENTITY_SERIALIZATION_FAILED" -> ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.JSON_PARSE_FAILURE,
                errorCode = "JSON_PARSE_FAILURE",
                detail = msg,
                retryable = false,
            )

            "USQUE_CONSUMER_HTTP_CLIENT_INITIALIZATION_FAILED",
            "USQUE_CONSUMER_RUNTIME_INITIALIZATION_FAILED" -> ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.KEY_GENERATION_FAILURE,
                errorCode = "KEY_GENERATION_FAILURE",
                detail = msg,
                retryable = false,
            )

            "USQUE_CONSUMER_REGISTRATION_FAILED" -> ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.UNKNOWN_REGISTRATION_ERROR,
                errorCode = "UNKNOWN_REGISTRATION_ERROR",
                detail = msg,
                retryable = true,
            )

            else -> {
                when (error) {
                    is UnknownHostException -> ClassifiedError(
                        category = WarpRegistrationDiagnostics.ErrorCategory.DNS_FAILURE,
                        errorCode = "DNS_FAILURE",
                        detail = error.javaClass.simpleName,
                        retryable = true,
                    )

                    is SSLHandshakeException, is SSLException -> ClassifiedError(
                        category = WarpRegistrationDiagnostics.ErrorCategory.TLS_FAILURE,
                        errorCode = "TLS_FAILURE",
                        detail = error.javaClass.simpleName,
                        retryable = false,
                    )

                    is SocketTimeoutException -> ClassifiedError(
                        category = WarpRegistrationDiagnostics.ErrorCategory.HTTP_TIMEOUT,
                        errorCode = "HTTP_TIMEOUT",
                        detail = error.javaClass.simpleName,
                        retryable = true,
                    )

                    is ConnectException, is NoRouteToHostException -> ClassifiedError(
                        category = WarpRegistrationDiagnostics.ErrorCategory.NETWORK_UNAVAILABLE,
                        errorCode = "NETWORK_UNAVAILABLE",
                        detail = error.javaClass.simpleName,
                        retryable = true,
                    )

                    else -> ClassifiedError(
                        category = WarpRegistrationDiagnostics.ErrorCategory.UNKNOWN_REGISTRATION_ERROR,
                        errorCode = "UNKNOWN_REGISTRATION_ERROR",
                        detail = msg.ifBlank { error.javaClass.simpleName },
                        retryable = false,
                    )
                }
            }
        }
    }

    fun classifyHttpStatus(status: Int?, detail: String? = null): ClassifiedError =
        when (status) {
            429 -> ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.RATE_LIMITED,
                errorCode = "RATE_LIMITED",
                httpStatus = 429,
                detail = detail,
                retryable = true,
            )

            400, 401, 403, 422 -> ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.REGISTRATION_REJECTED,
                errorCode = "REGISTRATION_REJECTED",
                httpStatus = status,
                detail = detail,
                retryable = false,
            )

            in 500..599 -> ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.HTTP_ERROR,
                errorCode = "HTTP_ERROR",
                httpStatus = status,
                detail = detail,
                retryable = true,
            )

            else -> ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.HTTP_ERROR,
                errorCode = "HTTP_ERROR",
                httpStatus = status,
                detail = detail,
                retryable = false,
            )
        }

    fun probeEndpointNetworkCause(): ClassifiedError {
        val dnsStart = System.nanoTime()
        val addresses =
            try {
                InetAddress.getAllByName(WARP_API_HOST)
            } catch (e: UnknownHostException) {
                return ClassifiedError(
                    category = WarpRegistrationDiagnostics.ErrorCategory.DNS_FAILURE,
                    errorCode = "DNS_FAILURE",
                    detail = "DNS lookup failed in ${(System.nanoTime() - dnsStart) / 1_000_000}ms",
                    retryable = true,
                )
            } catch (e: Exception) {
                return ClassifiedError(
                    category = WarpRegistrationDiagnostics.ErrorCategory.NETWORK_UNAVAILABLE,
                    errorCode = "NETWORK_UNAVAILABLE",
                    detail = e.javaClass.simpleName,
                    retryable = true,
                )
            }
        if (addresses.isEmpty()) {
            return ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.DNS_FAILURE,
                errorCode = "DNS_FAILURE",
                detail = "Empty DNS result for $WARP_API_HOST",
                retryable = true,
            )
        }
        var connection: HttpURLConnection? = null
        return try {
            val url = URL(WARP_API_URL)
            connection =
                (url.openConnection() as HttpsURLConnection).apply {
                    requestMethod = "HEAD"
                    connectTimeout = 5000
                    readTimeout = 5000
                    instanceFollowRedirects = false
                }
            val code = connection.responseCode
            ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.HTTP_ERROR,
                errorCode = "HTTP_ERROR",
                httpStatus = code,
                detail = "Probe reached endpoint (HTTP $code)",
                retryable = code >= 500 || code == 429,
            )
        } catch (e: SocketTimeoutException) {
            ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.HTTP_TIMEOUT,
                errorCode = "HTTP_TIMEOUT",
                detail = "TLS/HTTP probe timed out",
                retryable = true,
            )
        } catch (e: SSLHandshakeException) {
            ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.TLS_FAILURE,
                errorCode = "TLS_FAILURE",
                detail = "TLS handshake failed: ${e.javaClass.simpleName}",
                retryable = false,
            )
        } catch (e: SSLException) {
            ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.TLS_FAILURE,
                errorCode = "TLS_FAILURE",
                detail = "TLS error: ${e.javaClass.simpleName}",
                retryable = false,
            )
        } catch (e: ConnectException) {
            ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.NETWORK_UNAVAILABLE,
                errorCode = "NETWORK_UNAVAILABLE",
                detail = "Connection refused/unreachable",
                retryable = true,
            )
        } catch (e: NoRouteToHostException) {
            ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.NETWORK_UNAVAILABLE,
                errorCode = "NETWORK_UNAVAILABLE",
                detail = "No route to host",
                retryable = true,
            )
        } catch (e: Exception) {
            ClassifiedError(
                category = WarpRegistrationDiagnostics.ErrorCategory.NETWORK_UNAVAILABLE,
                errorCode = "NETWORK_UNAVAILABLE",
                detail = e.javaClass.simpleName,
                retryable = true,
            )
        } finally {
            runCatching { connection?.disconnect() }
        }
    }

    private fun categoryForCode(code: String): WarpRegistrationDiagnostics.ErrorCategory =
        when (code) {
            "NETWORK_UNAVAILABLE" -> WarpRegistrationDiagnostics.ErrorCategory.NETWORK_UNAVAILABLE
            "DNS_FAILURE" -> WarpRegistrationDiagnostics.ErrorCategory.DNS_FAILURE
            "TLS_FAILURE" -> WarpRegistrationDiagnostics.ErrorCategory.TLS_FAILURE
            "HTTP_TIMEOUT" -> WarpRegistrationDiagnostics.ErrorCategory.HTTP_TIMEOUT
            "HTTP_ERROR" -> WarpRegistrationDiagnostics.ErrorCategory.HTTP_ERROR
            "RATE_LIMITED" -> WarpRegistrationDiagnostics.ErrorCategory.RATE_LIMITED
            "REGISTRATION_REJECTED", "INVALID_LICENSE_KEY" ->
                WarpRegistrationDiagnostics.ErrorCategory.REGISTRATION_REJECTED
            "INVALID_RESPONSE" -> WarpRegistrationDiagnostics.ErrorCategory.INVALID_RESPONSE
            "JSON_PARSE_FAILURE" -> WarpRegistrationDiagnostics.ErrorCategory.JSON_PARSE_FAILURE
            "KEY_GENERATION_FAILURE" -> WarpRegistrationDiagnostics.ErrorCategory.KEY_GENERATION_FAILURE
            "KEY_STORAGE_FAILURE" -> WarpRegistrationDiagnostics.ErrorCategory.KEY_STORAGE_FAILURE
            "ACCOUNT_PERSISTENCE_FAILURE",
            "INITIAL_IDENTITY_COMMIT_FAILED",
            "INITIAL_IDENTITY_REPAIR_REQUIRED" ->
                WarpRegistrationDiagnostics.ErrorCategory.ACCOUNT_PERSISTENCE_FAILURE
            "MASQUE_CONFIG_FAILURE", "IDENTITY_INVALID" ->
                WarpRegistrationDiagnostics.ErrorCategory.MASQUE_CONFIG_FAILURE
            else -> WarpRegistrationDiagnostics.ErrorCategory.UNKNOWN_REGISTRATION_ERROR
        }
}
