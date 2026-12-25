import Foundation
import Testing

@Suite("When an account is fetched")
struct FetchDueTests {
    private let now = instant("2026-12-18T12:00:00-05:00")

    private func state(fetchedAgo: TimeInterval?, nextAllowedIn: TimeInterval = -1, rateLimits: Int = 0) -> AccountState {
        AccountState(loginID: "login", fetchedAt: fetchedAgo.map { now.addingTimeInterval(-$0) },
                     nextFetchAllowed: now.addingTimeInterval(nextAllowedIn), rateLimitStreak: rateLimits)
    }

    @Test("An account never fetched is always due")
    func neverFetched() {
        #expect(isFetchDue(nil, force: false, now: now))
        #expect(isFetchDue(nil, force: true, now: now))
    }

    @Test("Recent data is reused by a normal refresh and refetched by Refresh")
    func recentData() {
        let fresh = state(fetchedAgo: 30)
        #expect(!isFetchDue(fresh, force: false, now: now))
        #expect(isFetchDue(fresh, force: true, now: now))
    }

    @Test("Data exactly MIN_FETCH_GAP old is due again")
    func gapBoundary() {
        #expect(isFetchDue(state(fetchedAgo: MIN_FETCH_GAP), force: false, now: now))
        #expect(!isFetchDue(state(fetchedAgo: MIN_FETCH_GAP - 1), force: false, now: now))
    }

    @Test("After a failure such as a missing login, Refresh retries at once and a normal refresh waits")
    func afterFailure() {
        let failed = state(fetchedAgo: nil, nextAllowedIn: 45)
        #expect(!isFetchDue(failed, force: false, now: now))
        #expect(isFetchDue(failed, force: true, now: now))
    }

    @Test("A rate-limited account waits out its backoff, even for Refresh")
    func rateLimited() {
        let backingOff = state(fetchedAgo: 600, nextAllowedIn: 300, rateLimits: 1)
        #expect(!isFetchDue(backingOff, force: false, now: now))
        #expect(!isFetchDue(backingOff, force: true, now: now))
    }

    @Test("Once the backoff has passed, a rate-limited account is due")
    func backoffOver() {
        let waited = state(fetchedAgo: 600, nextAllowedIn: 0, rateLimits: 2)
        #expect(isFetchDue(waited, force: false, now: now))
        #expect(isFetchDue(waited, force: true, now: now))
    }
}

@Suite("When the background refresh fetches an account")
struct AutoFetchDueTests {
    private let now = instant("2026-12-18T12:00:00-05:00")
    private let fiveMinutes: TimeInterval = 300

    private func state(checkedAgo: TimeInterval, nextAllowedIn: TimeInterval = -1, retriesEarly: Bool = false) -> AccountState {
        AccountState(loginID: "login", checkedAt: now.addingTimeInterval(-checkedAgo),
                     nextFetchAllowed: now.addingTimeInterval(nextAllowedIn), retriesEarly: retriesEarly)
    }

    @Test("An account never checked is due")
    func neverChecked() {
        #expect(isAutoFetchDue(nil, every: fiveMinutes, now: now))
    }

    @Test("A checked account is due once the interval has passed", arguments: [(299.0, false), (300, true), (28_800, true)])
    func interval(checkedAgo: TimeInterval, isDue: Bool) {
        #expect(isAutoFetchDue(state(checkedAgo: checkedAgo), every: fiveMinutes, now: now) == isDue)
    }

    @Test("A shorter interval applies to the wait already under way")
    func shorterInterval() {
        let checked = state(checkedAgo: 180)
        #expect(!isAutoFetchDue(checked, every: 1800, now: now))
        #expect(isAutoFetchDue(checked, every: 120, now: now))
    }

    @Test("A lost connection or a rate limit retries when its own wait is over, not after the interval")
    func earlyRetry() {
        #expect(!isAutoFetchDue(state(checkedAgo: 30, nextAllowedIn: 30, retriesEarly: true), every: 1800, now: now))
        #expect(isAutoFetchDue(state(checkedAgo: 60, nextAllowedIn: 0, retriesEarly: true), every: 1800, now: now))
    }

    @Test("A rate limit longer than the interval still holds")
    func longRateLimit() {
        #expect(!isAutoFetchDue(state(checkedAgo: 600, nextAllowedIn: 300, retriesEarly: true), every: fiveMinutes, now: now))
    }

    @Test("A login about to end gets one check in time to renew it, and one when it has ended", arguments: [
        // (seconds since the last check, seconds until the login ends, due)
        (60.0, 600.0, false), (60, 271, false), (60, 270, true), (60, 200, false), (120, 200, true), (60, 0, true), (60, -90, false),
    ])
    func loginEnding(checkedAgo: TimeInterval, endsIn: TimeInterval, isDue: Bool) {
        var ending = state(checkedAgo: checkedAgo)
        ending.loginExpiresAt = now.addingTimeInterval(endsIn)
        #expect(isAutoFetchDue(ending, every: 900, now: now) == isDue)
    }

    @Test("A login problem waits for the interval instead of retrying every minute")
    func loginProblem() {
        #expect(!isAutoFetchDue(state(checkedAgo: 90), every: fiveMinutes, now: now))
    }
}

@Suite("The saved refresh interval")
struct RefreshIntervalTests {
    @Test("Fifteen minutes unless another is saved", arguments: [(nil, 900.0), (0, 900), (5, 300), (60, 3600)] as [(Int?, TimeInterval)])
    func interval(saved: Int?, seconds: TimeInterval) throws {
        let name = "menuki-refresh-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        if let saved { defaults.set(saved, forKey: "refreshMinutes") }
        #expect(savedRefreshInterval(in: defaults) == seconds)
    }
}
