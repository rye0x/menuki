import Foundation

/// Tokens of one reply, split the way providers price them.
struct TokenBreakdown {
    var input = 0
    var output = 0
    var cacheWrite5m = 0
    var cacheWrite1h = 0
    var cacheRead = 0

    var total: Int { input + output + cacheWrite5m + cacheWrite1h + cacheRead }
    /// Everything the model read for this reply, cached or not.
    var promptTokens: Int { input + cacheWrite5m + cacheWrite1h + cacheRead }
}

/// One reply from a model, as recorded in a tool's local history.
struct ReplyRecord {
    let id: String
    let sessionID: String
    let model: String
    let timestamp: Date
    let tokens: TokenBreakdown
    var isFast = false
}
