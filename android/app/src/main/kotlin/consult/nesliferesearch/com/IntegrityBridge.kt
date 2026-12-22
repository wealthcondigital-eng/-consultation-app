package consult.nesliferesearch.com

import android.content.Context
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.StandardIntegrityException
import com.google.android.play.core.integrity.StandardIntegrityManager.PrepareIntegrityTokenRequest
import com.google.android.play.core.integrity.StandardIntegrityManager.StandardIntegrityTokenProvider
import com.google.android.play.core.integrity.StandardIntegrityManager.StandardIntegrityTokenRequest
import com.google.android.play.core.integrity.model.StandardIntegrityErrorCode
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

/**
 * Google Play Integrity (standard requests), for `lib/core/integrity/play_integrity.dart`.
 *
 * `token(projectNumber, action, nonce)` answers with a token Play has signed,
 * bound to SHA-256 hex of `"<action>:<nonce>"`. The server recomputes that hash
 * from the route it is serving and the nonce header, so a token taken for one
 * action does not pass on another (see `api/src/integrity/play-integrity.ts`).
 *
 * The token provider is prepared once (the slow part, a few hundred ms) and
 * reused; if Play says it has gone stale it is prepared again and the request
 * retried once. Failures come back as a short error code for the server log;
 * the app never refuses anything because of them.
 */
class IntegrityBridge(context: Context, messenger: BinaryMessenger) {
    private val manager = IntegrityManagerFactory.createStandard(context.applicationContext)
    private var provider: StandardIntegrityTokenProvider? = null
    private var preparedFor = 0L

    init {
        MethodChannel(messenger, "consult/integrity").setMethodCallHandler { call, result ->
            when (call.method) {
                "token" -> {
                    val projectNumber = (call.argument<Any>("projectNumber") as? Number)?.toLong()
                    val action = call.argument<String>("action")
                    val nonce = call.argument<String>("nonce")
                    if (projectNumber == null || projectNumber <= 0 || action == null || nonce == null) {
                        result.error("bad_arguments", "projectNumber, action and nonce are required", null)
                    } else {
                        token(projectNumber, requestHash(action, nonce), result, retry = true)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun requestHash(action: String, nonce: String): String =
        MessageDigest.getInstance("SHA-256")
            .digest("$action:$nonce".toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }

    private fun token(projectNumber: Long, hash: String, result: MethodChannel.Result, retry: Boolean) {
        withProvider(projectNumber, result) { ready ->
            ready.request(StandardIntegrityTokenRequest.builder().setRequestHash(hash).build())
                .addOnSuccessListener { result.success(it.token()) }
                .addOnFailureListener { error ->
                    val code = (error as? StandardIntegrityException)?.errorCode
                    if (retry && code == StandardIntegrityErrorCode.INTEGRITY_TOKEN_PROVIDER_INVALID) {
                        provider = null
                        token(projectNumber, hash, result, retry = false)
                    } else {
                        result.error(errorCode(error), error.message, null)
                    }
                }
        }
    }

    private fun withProvider(
        projectNumber: Long,
        result: MethodChannel.Result,
        then: (StandardIntegrityTokenProvider) -> Unit,
    ) {
        val ready = provider
        if (ready != null && preparedFor == projectNumber) {
            then(ready)
            return
        }
        manager.prepareIntegrityToken(
            PrepareIntegrityTokenRequest.builder().setCloudProjectNumber(projectNumber).build(),
        )
            .addOnSuccessListener {
                provider = it
                preparedFor = projectNumber
                then(it)
            }
            .addOnFailureListener { result.error(errorCode(it), it.message, null) }
    }

    /** `play_<n>` for Play's own error codes (see StandardIntegrityErrorCode), else the class. */
    private fun errorCode(error: Exception): String =
        (error as? StandardIntegrityException)?.let { "play_${it.errorCode}" }
            ?: error.javaClass.simpleName
}
