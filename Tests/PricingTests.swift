import Foundation
import Testing

/// USD per million tokens, copied from https://platform.claude.com/docs/en/about-claude/pricing
/// (checked December 18, 2026): base input, 5-minute cache write, 1-hour cache write, cache hit, output.
private let PRICING_PAGE: [String: (input: Double, write5m: Double, write1h: Double, read: Double, output: Double)] = [
    "claude-fable-5-2": (8, 10, 16, 0.20, 40),
    "claude-mythos-5-2": (8, 10, 16, 0.20, 40),
    "claude-fable-5-1": (10, 12.50, 20, 0.25, 50),
    "claude-mythos-5-1": (10, 12.50, 20, 0.25, 50),
    "claude-fable-5": (10, 12.50, 20, 1, 50),
    "claude-mythos-5": (10, 12.50, 20, 1, 50),
    "claude-opus-5-5": (4, 5, 8, 0.20, 20),
    "claude-opus-5": (5, 6.25, 10, 0.50, 25),
    "claude-opus-4-8": (5, 6.25, 10, 0.50, 25),
    "claude-opus-4-7": (5, 6.25, 10, 0.50, 25),
    "claude-opus-4-6": (5, 6.25, 10, 0.50, 25),
    "claude-opus-4-5": (5, 6.25, 10, 0.50, 25),
    "claude-opus-4-1": (15, 18.75, 30, 1.50, 75),
    "claude-opus-4": (15, 18.75, 30, 1.50, 75),
    "claude-sonnet-5-5": (2, 2.50, 4, 0.10, 10),
    "claude-sonnet-5": (2, 2.50, 4, 0.20, 10),
    "claude-sonnet-4-6": (3, 3.75, 6, 0.30, 15),
    "claude-sonnet-4-5": (3, 3.75, 6, 0.30, 15),
    "claude-sonnet-4": (3, 3.75, 6, 0.30, 15),
    "claude-haiku-4-5": (1, 1.25, 2, 0.10, 5),
]

private func reply(_ model: String, _ tokens: TokenBreakdown, fast: Bool = false) -> ReplyRecord {
    ReplyRecord(id: UUID().uuidString, sessionID: "s", model: model, timestamp: .now, tokens: tokens, isFast: fast)
}

private let MILLION = 1_000_000

@Suite("Pricing")
struct PricingTests {
    @Test("Every priced model is checked against the pricing page")
    func everyModelIsCovered() {
        // Haiku 5.5 is priced by prompt length, so it has its own tests below.
        #expect(Set(CLAUDE_PRICES.keys) == Set(PRICING_PAGE.keys).union(["claude-haiku-5-5"]))
    }

    @Test("A million tokens of each kind costs the page's price", arguments: PRICING_PAGE.keys.sorted())
    func millionTokenPrices(model: String) throws {
        let page = try #require(PRICING_PAGE[model])
        #expect(isClose(estimatedCost(reply(model, TokenBreakdown(input: MILLION))), page.input))
        #expect(isClose(estimatedCost(reply(model, TokenBreakdown(cacheWrite5m: MILLION))), page.write5m))
        #expect(isClose(estimatedCost(reply(model, TokenBreakdown(cacheWrite1h: MILLION))), page.write1h))
        #expect(isClose(estimatedCost(reply(model, TokenBreakdown(cacheRead: MILLION))), page.read))
        #expect(isClose(estimatedCost(reply(model, TokenBreakdown(output: MILLION))), page.output))
    }

    @Test("A mixed reply adds every part")
    func mixedReply() {
        // Opus 5.5: 1,000 input × $4 + 2,000 5m writes × $5 + 3,000 1h writes × $8
        //           + 10,000 reads × $0.20 + 500 output × $20, all per million.
        let tokens = TokenBreakdown(input: 1_000, output: 500, cacheWrite5m: 2_000, cacheWrite1h: 3_000, cacheRead: 10_000)
        #expect(isClose(estimatedCost(reply("claude-opus-5-5", tokens)), 0.004 + 0.010 + 0.024 + 0.002 + 0.010))
    }

    @Test("A date suffix doesn't change the price")
    func dateSuffix() {
        #expect(modelPriceKey("claude-sonnet-4-5-20250929") == "claude-sonnet-4-5")
        #expect(isClose(estimatedCost(reply("claude-sonnet-4-5-20250929", TokenBreakdown(input: MILLION))), 3))
        #expect(modelPriceKey("claude-opus-5-5") == "claude-opus-5-5")
    }

    @Test("Unknown and non-Claude models have no price")
    func unknownModels() {
        #expect(estimatedCost(reply("gpt-6.3-astra", TokenBreakdown(input: MILLION))) == nil)
        #expect(estimatedCost(reply("claude-opus-9-9", TokenBreakdown(input: MILLION))) == nil)
        #expect(estimatedCost(reply("", TokenBreakdown(input: MILLION))) == nil)
    }

    @Test("A reply with no tokens costs nothing")
    func zeroTokens() {
        #expect(estimatedCost(reply("claude-opus-5-5", TokenBreakdown())) == 0)
    }

    @Test("Fast mode uses the fast price, and cache multipliers apply on top of it")
    func fastMode() {
        // Page: Opus 5.5 fast $8 / $40; Fable 5.2 fast $16 / $80; cache hits stay 0.05× (Opus 5.5) of the input price.
        #expect(isClose(estimatedCost(reply("claude-opus-5-5", TokenBreakdown(input: MILLION), fast: true)), 8))
        #expect(isClose(estimatedCost(reply("claude-opus-5-5", TokenBreakdown(output: MILLION), fast: true)), 40))
        #expect(isClose(estimatedCost(reply("claude-opus-5-5", TokenBreakdown(cacheRead: MILLION), fast: true)), 0.40))
        #expect(isClose(estimatedCost(reply("claude-fable-5-2", TokenBreakdown(output: MILLION), fast: true)), 80))
        #expect(isClose(estimatedCost(reply("claude-opus-5", TokenBreakdown(input: MILLION), fast: true)), 10))
    }

    @Test("A model without fast mode keeps its standard price when marked fast")
    func fastWithoutFastPrice() {
        #expect(isClose(estimatedCost(reply("claude-sonnet-5-5", TokenBreakdown(input: MILLION), fast: true)), 2))
    }

    @Test("Haiku 5.5 uses the higher price only for prompts over 100,000 tokens")
    func haikuLongPrompt() {
        // Page: up to 100,000 prompt tokens $0.10 in / $0.50 out; over it $0.50 / $2.50.
        #expect(isClose(estimatedCost(reply("claude-haiku-5-5", TokenBreakdown(input: 100_000))), 0.010))
        #expect(isClose(estimatedCost(reply("claude-haiku-5-5", TokenBreakdown(input: 100_001))), 0.0500005))
        // Cache reads and writes count toward the prompt length.
        #expect(isClose(estimatedCost(reply("claude-haiku-5-5", TokenBreakdown(input: 1, cacheRead: 100_000))),
                        (1 * 0.50 + 100_000 * 0.05) / 1_000_000))
        // Output alone never makes a long prompt.
        #expect(isClose(estimatedCost(reply("claude-haiku-5-5", TokenBreakdown(output: 200_000))), 0.10))
    }
}
