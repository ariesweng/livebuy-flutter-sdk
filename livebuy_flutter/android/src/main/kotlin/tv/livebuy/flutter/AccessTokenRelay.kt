package tv.livebuy.flutter

import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CancellableContinuation
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withTimeoutOrNull
import tv.livebuy.sdk.models.LBAccessToken
import tv.livebuy.sdk.models.LBAccessTokenProvider
import tv.livebuy.sdk.models.LBAccessTokenRequest
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/**
 * Native → Dart bridge for access-token mode (sdk-access-token-flutter-core).
 *
 * The native core calls the provider from [makeProvider] whenever it needs a
 * token; the relay asks Dart through the reverse `requestAccessToken` call on the
 * `tv.livebuy/sdk` channel (the Dart handler runs the host's
 * `LBConfigOptions.accessTokenProvider` and returns `{token, expiresAt}`).
 *
 * - [invoke] must run the channel call on the main thread (the production
 *   instance posts to the main looper).
 * - A request with no answer within [timeoutMs] (15 s) fails with
 *   [AccessTokenRelayException] — deliberately NOT a `CancellationException`, so
 *   the core reports it as a failed call instead of a cancellation.
 * - [reset] (every `configure`) fails the requests still waiting.
 */
internal class AccessTokenRelay(
    private val timeoutMs: Long = DEFAULT_TIMEOUT_MS,
    private val invoke: (method: String, arguments: Any?, reply: MethodChannel.Result) -> Unit,
) {

    private val lock = Any()
    private val pending = mutableMapOf<Int, CancellableContinuation<LBAccessToken>>()
    private var nextId = 0

    fun makeProvider(): LBAccessTokenProvider = { request -> request(request) }

    suspend fun request(request: LBAccessTokenRequest): LBAccessToken =
        withTimeoutOrNull(timeoutMs) { awaitReply(request) }
            ?: throw AccessTokenRelayException("access token provider did not answer within ${timeoutMs / 1000} s")

    /** Fail every request still waiting (called on each `configure`). */
    fun reset() {
        val waiting = synchronized(lock) {
            val copy = pending.values.toList()
            pending.clear()
            copy
        }
        waiting.forEach {
            if (it.isActive) it.resumeWithException(AccessTokenRelayException("access token request ended by a new configure"))
        }
    }

    private suspend fun awaitReply(request: LBAccessTokenRequest): LBAccessToken =
        suspendCancellableCoroutine { cont ->
            val id = synchronized(lock) { nextId += 1; pending[nextId] = cont; nextId }
            cont.invokeOnCancellation { synchronized(lock) { pending.remove(id) } }
            invoke(METHOD, arguments(request), object : MethodChannel.Result {
                override fun success(result: Any?) = finish(id) { parseReply(result) }
                override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) =
                    finish(id) { throw AccessTokenRelayException("access token provider failed ($errorCode): ${errorMessage ?: ""}") }
                override fun notImplemented() =
                    finish(id) { throw AccessTokenRelayException("access token provider not implemented on the Dart side") }
            })
        }

    /** Resume [id] once; replies after a timeout or [reset] are ignored. */
    private fun finish(id: Int, produce: () -> LBAccessToken) {
        val cont = synchronized(lock) { pending.remove(id) } ?: return
        if (!cont.isActive) return
        runCatching(produce)
            .onSuccess { cont.resume(it) }
            .onFailure { cont.resumeWithException(it) }
    }

    companion object {
        const val METHOD = "requestAccessToken"
        const val DEFAULT_TIMEOUT_MS = 15_000L

        fun arguments(request: LBAccessTokenRequest): Map<String, Any> = buildMap {
            put("shopId", request.shopId)
            put("reason", wireName(request.reason))
            request.memberId?.let { put("memberId", it) }
            request.memberName?.let { put("memberName", it) }
        }

        fun wireName(reason: LBAccessTokenRequest.Reason): String = when (reason) {
            LBAccessTokenRequest.Reason.INITIAL -> "initial"
            LBAccessTokenRequest.Reason.EXPIRING -> "expiring"
            LBAccessTokenRequest.Reason.REJECTED -> "rejected"
            LBAccessTokenRequest.Reason.USER_CHANGED -> "userChanged"
        }

        /** Decode Dart's `{token: String, expiresAt: Unix seconds}` reply. */
        fun parseReply(reply: Any?): LBAccessToken {
            val map = reply as? Map<*, *> ?: throw AccessTokenRelayException("access token provider returned an invalid token")
            val token = map["token"] as? String
            val expiresAt = (map["expiresAt"] as? Number)?.toLong()
            if (token.isNullOrEmpty() || expiresAt == null) {
                throw AccessTokenRelayException("access token provider returned an invalid token")
            }
            return LBAccessToken(token, expiresAtUnixSeconds = expiresAt)
        }
    }
}

/** Failure of a Dart-side token request (timeout, re-configure, provider error, bad reply). */
internal class AccessTokenRelayException(message: String) : Exception(message)
