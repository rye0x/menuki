import Foundation

/// Anthropic API list prices in USD per million tokens, from the pricing page on PRICES_CHECKED_ON.
let PRICING_SOURCE = URL(string: "https://platform.claude.com/docs/en/about-claude/pricing")!
let PRICES_CHECKED_ON = "December 18, 2026"
let TOKENS_PER_PRICE_UNIT = 1_000_000.0
/// Cache writes cost a multiple of the input price on every model.
let CACHE_WRITE_5M_MULTIPLIER = 1.25
let CACHE_WRITE_1H_MULTIPLIER = 2.0
let STANDARD_CACHE_READ_MULTIPLIER = 0.1

struct ModelPrice {
    struct Rates {
        let input: Double
        let output: Double
    }

    let standard: Rates
    var cacheReadMultiplier = STANDARD_CACHE_READ_MULTIPLIER
    var fast: Rates?
    /// Prompts over `threshold` tokens use `rates` instead.
    var longPrompt: (threshold: Int, rates: Rates)?

    func rates(promptTokens: Int, isFast: Bool) -> Rates {
        if isFast, let fast { return fast }
        if let longPrompt, promptTokens > longPrompt.threshold { return longPrompt.rates }
        return standard
    }
}

private func price(_ input: Double, _ output: Double, cacheRead: Double = STANDARD_CACHE_READ_MULTIPLIER,
                   fast: (Double, Double)? = nil) -> ModelPrice {
    ModelPrice(standard: .init(input: input, output: output), cacheReadMultiplier: cacheRead,
               fast: fast.map { .init(input: $0.0, output: $0.1) })
}

/// Keyed by model ID without a date suffix.
let CLAUDE_PRICES: [String: ModelPrice] = [
    "claude-fable-5-2": price(8, 40, cacheRead: 0.025, fast: (16, 80)),
    "claude-mythos-5-2": price(8, 40, cacheRead: 0.025, fast: (16, 80)),
    "claude-fable-5-1": price(10, 50, cacheRead: 0.025),
    "claude-mythos-5-1": price(10, 50, cacheRead: 0.025),
    "claude-fable-5": price(10, 50),
    "claude-mythos-5": price(10, 50),
    "claude-opus-5-5": price(4, 20, cacheRead: 0.05, fast: (8, 40)),
    "claude-opus-5": price(5, 25, fast: (10, 50)),
    "claude-opus-4-8": price(5, 25),
    "claude-opus-4-7": price(5, 25),
    "claude-opus-4-6": price(5, 25),
    "claude-opus-4-5": price(5, 25),
    "claude-opus-4-1": price(15, 75),
    "claude-opus-4": price(15, 75),
    "claude-sonnet-5-5": price(2, 10, cacheRead: 0.05),
    "claude-sonnet-5": price(2, 10),
    "claude-sonnet-4-6": price(3, 15),
    "claude-sonnet-4-5": price(3, 15),
    "claude-sonnet-4": price(3, 15),
    "claude-haiku-5-5": ModelPrice(standard: .init(input: 0.10, output: 0.50),
                                   longPrompt: (100_000, .init(input: 0.50, output: 2.50))),
    "claude-haiku-4-5": price(1, 5),
]

/// "claude-sonnet-4-5-20250929" → "claude-sonnet-4-5".
func modelPriceKey(_ model: String) -> String {
    var parts = model.split(separator: "-")
    if let last = parts.last, last.count == 8, Int(last) != nil { parts.removeLast() }
    return parts.joined(separator: "-")
}

/// What the reply would cost at API list prices, or nil when the model isn't in the price list.
func estimatedCost(_ reply: ReplyRecord) -> Double? {
    guard let price = CLAUDE_PRICES[modelPriceKey(reply.model)] else { return nil }
    let tokens = reply.tokens
    let rates = price.rates(promptTokens: tokens.promptTokens, isFast: reply.isFast)
    let inputCost = Double(tokens.input)
        + Double(tokens.cacheWrite5m) * CACHE_WRITE_5M_MULTIPLIER
        + Double(tokens.cacheWrite1h) * CACHE_WRITE_1H_MULTIPLIER
        + Double(tokens.cacheRead) * price.cacheReadMultiplier
    return (inputCost * rates.input + Double(tokens.output) * rates.output) / TOKENS_PER_PRICE_UNIT
}
