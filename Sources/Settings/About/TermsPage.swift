import SwiftUI

/// Plain-language terms. The MIT License in the repository is what actually applies.
struct TermsPage: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsPageHeader(title: "Terms of Use", subtitle: "The short version. The MIT License is what applies.")
            SettingsCard {
                InfoPoint(symbol: "chevron.left.forwardslash.chevron.right", title: "Free and open source",
                          detail: "Tokki is released under the MIT License. You can use, copy, change and share it. It is provided as is, without warranty of any kind.")
                Divider()
                InfoPoint(symbol: "person.badge.key", title: "Your accounts, your providers' terms",
                          detail: "Tokki uses your own logins to read your own usage. You remain responsible for following the terms of each service you connect, such as Anthropic and OpenAI.")
                Divider()
                InfoPoint(symbol: "exclamationmark.triangle", title: "Numbers are best effort",
                          detail: "Limits come from usage services that aren't officially documented and may change or stop working. Costs are estimates at public API list prices, not what your plan charges.")
                Divider()
                InfoPoint(symbol: "building.2", title: "Unofficial", detail: TRADEMARK_NOTICE)
            }
            Link("Read the full MIT License", destination: LICENSE_URL).font(.system(size: 11.5))
        }
    }
}
