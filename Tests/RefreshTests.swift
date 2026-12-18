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
