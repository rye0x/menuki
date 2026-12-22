import Foundation
import Testing

/// Grok Build's auth.json after signing in with a Cursor account.
private func authFile(token: String, extra: [String: Any] = [:]) -> String {
    json(["cursor::session": ["key": token, "auth_mode": "oidc", "oidc_issuer": "https://cursor.com"].merging(extra) { $1 }])
}

@Suite("Cursor login file")
struct CursorAuthTests {
    @Test("Token, email and expiry are read from auth.json")
    func readsAuth() throws {
        let folder = try TempFolder()
        let expiry = instant("2027-01-01T00:00:00Z")
        let token = makeJWT(["exp": expiry.timeIntervalSince1970, "email": "tester@example.com"])
        try folder.write(authFile(token: token), to: "auth.json")
        let auth = try readCursorAuth(in: folder.url)
        #expect(auth.accessToken == token)
        #expect(auth.email == "tester@example.com")
        #expect(auth.expiresAt == expiry)
    }

    @Test("A login that names no email still counts as signed in")
    func unnamedLogin() throws {
        let folder = try TempFolder()
        try folder.write(authFile(token: makeJWT(["sub": "auth0|user"])), to: "auth.json")
        #expect(LoginFolder.signedInEmail(provider: .cursor, configDir: folder.url.path) == "Cursor account")
        #expect(LoginFolder.signedInEmail(provider: .cursor, configDir: folder.url.path + "/missing") == nil)
    }

    @Test("No file, a corrupt file, an xAI login or an encrypted token all mean not signed in",
          arguments: [nil, "{not json", "[]", #"{"https://auth.x.ai::user-1":{"key":"a.e30.c"}}"#,
                      authFile(token: "cursor-safe-storage:v1:djEw")])
    func notSignedIn(contents: String?) throws {
        let folder = try TempFolder()
        if let contents { try folder.write(contents, to: "auth.json") }
        #expect(errorMessage { _ = try readCursorAuth(in: folder.url) } == "No Cursor login in \(folder.url.path).")
    }

    @Test("An expired token stops before any request is sent")
    func expiredToken() async throws {
        let folder = try TempFolder()
        try folder.write(authFile(token: makeJWT(["exp": Date.now.timeIntervalSince1970 - 60])), to: "auth.json")
        let account = AccountConfig(name: "Cursor", menuLabel: "C", provider: .cursor, configDir: folder.url.path, accent: .sky)
        let message = await errorMessage { _ = try await fetchCursorUsage(for: account) }
        #expect(message == "Login expired. Open Grok Build for \(folder.url.path) once.")
    }
}

/// Response shapes follow the fixtures in OpenUsage's tests (github.com/robinebers/openusage).
@Suite("Cursor usage response")
struct CursorUsageTests {
    private func windows(_ body: String) throws -> [UsageWindow] { try parseCursorUsage(Data(body.utf8)) }

    @Test("A monthly plan shows its total, both model pools and on-demand spend")
    func monthlyPlan() throws {
        let windows = try windows(#"""
        {"billingCycleStart":"1761955200000","billingCycleEnd":"1764547200000","enabled":true,
         "planUsage":{"apiPercentUsed":40,"autoPercentUsed":20,"limit":40000,"remaining":30000,"totalPercentUsed":25},
         "spendLimitUsage":{"individualLimit":50000,"individualRemaining":38000,"limitType":"user"}}
        """#)
        #expect(windows.map(\.title) == ["Current month", "Current month (Cursor)", "Current month (Other)", "On-demand spend"])
        #expect(windows.map(\.percent) == [25, 20, 40, 24])
        #expect(windows.map(\.kind) == [.monthly, .other, .other, .other])
        #expect(windows.allSatisfy { $0.resetsAt == Date(timeIntervalSince1970: 1_764_547_200) })
    }

    @Test("An account merged with X and Grok shows one weekly allowance")
    func weeklyPlan() throws {
        let windows = try windows(#"""
        {"billingCycleStart":"1794728276119","billingCycleEnd":"1795333076119","enabled":true,
         "planUsage":{"autoPercentUsed":0.108,"totalPercentUsed":0.108},"spendLimitUsage":{"limitType":"user"}}
        """#)
        #expect(windows.map(\.kind) == [.weekly])
        #expect(windows.first?.title == "Current week")
    }

    @Test("Without a total percentage, it comes from what was spent or what remains", arguments: [
        #"{"limit":2000,"totalSpend":500}"#, #"{"limit":"2000","remaining":"1500"}"#,
    ])
    func totalFromBudget(plan: String) throws {
        let windows = try windows(#"{"planUsage":\#(plan)}"#)
        #expect(windows.map(\.percent) == [25])
        #expect(windows.first?.resetsAt == nil)
    }

    @Test("No on-demand limit means no on-demand row")
    func noSpendLimit() throws {
        let windows = try windows(#"{"planUsage":{"totalPercentUsed":5},"spendLimitUsage":{"individualLimit":0,"individualUsed":10}}"#)
        #expect(windows.map(\.id) == ["plan"])
    }

    @Test("An account without a plan says so", arguments: [#"{"enabled":false,"planUsage":{"totalPercentUsed":5}}"#, "{}"])
    func noPlan(body: String) {
        #expect(errorMessage { _ = try windows(body) } == "No active Cursor plan on this account.")
    }

    @Test("A response that isn't the usage object is rejected", arguments: ["[]", "not json", #"{"planUsage":{}}"#, #"{"planUsage":{"limit":0}}"#])
    func badResponses(body: String) {
        #expect(errorMessage { _ = try windows(body) } == "Unexpected response from the usage service.")
    }
}
