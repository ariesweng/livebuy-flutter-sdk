import Flutter
import Foundation
import LivebuySDK

/// Native → Dart bridge for access-token mode (sdk-access-token-flutter-core).
///
/// The native core calls the provider built by `makeProvider()` whenever it needs
/// a token; the relay asks Dart through the reverse `requestAccessToken` call on
/// the `tv.livebuy/sdk` channel (the Dart handler runs the host's
/// `LBConfigOptions.accessTokenProvider` and returns `{token, expiresAt}`).
///
/// - The channel is invoked on the main thread, as Flutter requires.
/// - A request that gets no answer within `timeout` (15 s) fails.
/// - `reset()` (every `configure`) fails the requests still waiting, so a
///   re-configure never leaves the previous provider's callers hanging.
/// `@unchecked Sendable`: all mutable state is guarded by `lock`.
final class AccessTokenRelay: @unchecked Sendable {

    typealias Invoke = (_ method: String, _ arguments: Any?, _ reply: @escaping (Any?) -> Void) -> Void

    static let defaultTimeout: TimeInterval = 15

    private let invoke: Invoke
    private let timeout: TimeInterval
    private let lock = NSLock()
    private var pending: [Int: CheckedContinuation<LBAccessToken, Error>] = [:]
    private var nextId = 0

    init(timeout: TimeInterval = AccessTokenRelay.defaultTimeout, invoke: @escaping Invoke) {
        self.timeout = timeout
        self.invoke = invoke
    }

    /// The production relay: reverse calls go through `channel` on the main thread.
    convenience init(channel: FlutterMethodChannel) {
        self.init { method, arguments, reply in
            DispatchQueue.main.async {
                channel.invokeMethod(method, arguments: arguments) { reply($0) }
            }
        }
    }

    func makeProvider() -> LBAccessTokenProvider {
        { [self] request in try await self.request(request) }
    }

    func request(_ request: LBAccessTokenRequest) async throws -> LBAccessToken {
        let id = register()
        return try await withCheckedThrowingContinuation { continuation in
            store(continuation, id: id)
            invoke("requestAccessToken", Self.arguments(for: request)) { [weak self] reply in
                self?.finish(id, with: Result { try Self.parseReply(reply) })
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) { [weak self] in
                self?.finish(id, with: .failure(AccessTokenRelayError.timedOut))
            }
        }
    }

    /// Fail every request still waiting (called on each `configure`).
    func reset() {
        lock.lock()
        let waiting = pending
        pending.removeAll()
        lock.unlock()
        waiting.values.forEach { $0.resume(throwing: AccessTokenRelayError.reconfigured) }
    }

    // MARK: - Pure helpers

    static func arguments(for request: LBAccessTokenRequest) -> [String: Any] {
        var args: [String: Any] = ["shopId": request.shopId, "reason": wireName(request.reason)]
        if let memberId = request.memberId { args["memberId"] = memberId }
        if let memberName = request.memberName { args["memberName"] = memberName }
        return args
    }

    /// The core's raw values are the wire names ("initial" / "expiring" /
    /// "rejected" / "userChanged"). Reading `rawValue` instead of switching keeps
    /// the plugin building against a binary core whose enum may gain cases.
    static func wireName(_ reason: LBAccessTokenRequest.Reason) -> String {
        reason.rawValue
    }

    /// Decode Dart's reply: `{token: String, expiresAt: Unix seconds}`, or a
    /// `FlutterError` / not-implemented marker → error.
    static func parseReply(_ reply: Any?) throws -> LBAccessToken {
        if let error = reply as? FlutterError {
            throw AccessTokenRelayError.providerFailed(code: error.code, message: error.message)
        }
        if let marker = reply as? NSObject, marker === FlutterMethodNotImplemented {
            throw AccessTokenRelayError.providerFailed(code: "NOT_IMPLEMENTED", message: nil)
        }
        guard let map = reply as? [String: Any],
              let token = map["token"] as? String, !token.isEmpty,
              let expiresAt = (map["expiresAt"] as? NSNumber)?.intValue else {
            throw AccessTokenRelayError.malformedReply
        }
        return LBAccessToken(token: token, expiresAtUnixSeconds: expiresAt)
    }

    // MARK: - Private

    private func register() -> Int {
        lock.lock(); defer { lock.unlock() }
        nextId += 1
        return nextId
    }

    private func store(_ continuation: CheckedContinuation<LBAccessToken, Error>, id: Int) {
        lock.lock(); defer { lock.unlock() }
        pending[id] = continuation
    }

    /// Resume `id` once; later calls (timeout after reply, reply after reset) are no-ops.
    private func finish(_ id: Int, with result: Result<LBAccessToken, Error>) {
        lock.lock()
        let continuation = pending.removeValue(forKey: id)
        lock.unlock()
        continuation?.resume(with: result)
    }
}

enum AccessTokenRelayError: Error, LocalizedError {
    case timedOut
    case reconfigured
    case malformedReply
    case providerFailed(code: String, message: String?)

    var errorDescription: String? {
        switch self {
        case .timedOut: return "access token provider did not answer within 15 s"
        case .reconfigured: return "access token request ended by a new configure"
        case .malformedReply: return "access token provider returned an invalid token"
        case let .providerFailed(code, message): return "access token provider failed (\(code)): \(message ?? "")"
        }
    }
}
