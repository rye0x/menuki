import SwiftUI

let MENU_BAR_HEIGHT: CGFloat = 22
let MENU_BAR_FONT_SIZE: CGFloat = 12.5
/// Compact stacked: label, session and week in one column. Digits and capitals need no room for
/// descenders or accents, so the lines sit tighter than normal text and all three fit the 22 pt status item.
let MENU_BAR_STACKED_FONT_SIZE: CGFloat = 10
let MENU_BAR_STACKED_LINE: CGFloat = 8
let MENU_BAR_STACKED_LABEL_FONT_SIZE: CGFloat = 7.5
let MENU_BAR_STACKED_LABEL_LINE: CGFloat = 6
/// Compact, label beside: the label sits next to the two numbers, so they can be a little larger.
let MENU_BAR_SIDE_FONT_SIZE: CGFloat = 10.5
let MENU_BAR_SIDE_LINE: CGFloat = 10
/// "Label and percent": a small label over one large number, both fitting the 22 pt status item.
let MENU_BAR_SMALL_LABEL_FONT_SIZE: CGFloat = 7.5
let MENU_BAR_SMALL_LABEL_LINE: CGFloat = 7
let MENU_BAR_LARGE_FONT_SIZE: CGFloat = 13
let MENU_BAR_LARGE_LINE: CGFloat = 13
let MENU_BAR_LABEL_FONT_SIZE: CGFloat = 11.5
let MENU_BAR_LOGO_SIZE: CGFloat = 16

/// What the menu bar shows. Drawn into an image for the menu bar, and shown live in Settings.
struct MenuBarContent: View {
    let entries: [MenuBarEntry]
    let style: MenuBarStyle
    let metric: MenuBarMetric

    var body: some View {
        HStack(spacing: style == .iconOnly ? 5 : 8) {
            if entries.isEmpty {
                Text("Tokki").font(.system(size: MENU_BAR_FONT_SIZE, weight: .medium))
            } else if style == .iconOnly {
                ForEach(distinctLogos) { BrandLogoView(logo: $0, size: MENU_BAR_LOGO_SIZE) }
            } else if style == .summary {
                summary
            } else {
                ForEach(entries) { MenuBarSegment(entry: $0, style: style, metric: metric) }
            }
        }
        .padding(.horizontal, 1)
        .frame(height: MENU_BAR_HEIGHT)
        .fixedSize()
    }

    private var distinctLogos: [BrandLogo] {
        entries.map(\.account.provider.logo).reduce(into: []) { logos, logo in
            if !logos.contains(logo) { logos.append(logo) }
        }
    }

    /// The one account closest to its limit, so a single number covers every account.
    @ViewBuilder private var summary: some View {
        if let nearest = MenuBarEntry.nearestToLimit(entries, metric: metric) { MenuBarSegment(entry: nearest, style: .summary, metric: metric) }
    }
}

struct MenuBarSegment: View {
    let entry: MenuBarEntry
    let style: MenuBarStyle
    let metric: MenuBarMetric

    private var session: UsageWindow? { entry.state?.window(for: .session) }
    private var weekly: UsageWindow? { entry.state?.window(for: .weekly) }
    private var chosen: UsageWindow? { entry.state?.window(for: metric) }
    private var tint: Color { entry.account.tint }

    var body: some View {
        HStack(spacing: 3) {
            switch style {
            case .compactStacked:
                VStack(spacing: 0) {
                    if entry.showsLabel {
                        Text(entry.account.menuLabel)
                            .font(.system(size: MENU_BAR_STACKED_LABEL_FONT_SIZE, weight: .heavy))
                            .foregroundStyle(.secondary)
                            .frame(height: MENU_BAR_STACKED_LABEL_LINE)
                    }
                    percent(session, size: MENU_BAR_STACKED_FONT_SIZE, weight: .semibold)
                        .frame(height: MENU_BAR_STACKED_LINE)
                    percent(weekly, size: MENU_BAR_STACKED_FONT_SIZE, weight: .semibold)
                        .frame(height: MENU_BAR_STACKED_LINE)
                }
            case .compactSide:
                label
                VStack(alignment: .trailing, spacing: 0) {
                    percent(session, size: MENU_BAR_SIDE_FONT_SIZE, weight: .semibold)
                        .frame(height: MENU_BAR_SIDE_LINE)
                    percent(weekly, size: MENU_BAR_SIDE_FONT_SIZE, weight: .semibold)
                        .frame(height: MENU_BAR_SIDE_LINE)
                }
            case .labelPercent:
                VStack(spacing: 0) {
                    if entry.showsLabel {
                        Text(entry.account.menuLabel)
                            .font(.system(size: MENU_BAR_SMALL_LABEL_FONT_SIZE, weight: .heavy))
                            .foregroundStyle(.secondary)
                            .frame(height: MENU_BAR_SMALL_LABEL_LINE)
                    }
                    percent(chosen, size: MENU_BAR_LARGE_FONT_SIZE, weight: .medium)
                        .frame(height: MENU_BAR_LARGE_LINE)
                }
            case .progressStacked:
                label
                VStack(spacing: 2.5) {
                    MenuBarMeter(window: session, tint: tint)
                    MenuBarMeter(window: weekly, tint: tint)
                }
            case .iconPercent:
                logo
                percent(chosen, size: MENU_BAR_FONT_SIZE, weight: .medium)
            case .iconOnly:
                logo
            case .percentReset:
                label
                percent(chosen, size: MENU_BAR_FONT_SIZE, weight: .medium)
                resetText
            case .rings:
                label
                MenuBarRings(outer: weekly, inner: session, tint: tint)
            case .battery:
                label
                MenuBarBattery(window: chosen)
            case .statusDot:
                label
                MenuBarStatusDot(percent: entry.state?.percent(for: .highest))
            case .summary:
                label
                percent(chosen, size: MENU_BAR_FONT_SIZE, weight: .medium)
            }
        }
        .monospacedDigit()
    }

    @ViewBuilder private var label: some View {
        if entry.showsLabel { labelText }
    }

    private var labelText: some View {
        Text(entry.account.menuLabel).font(.system(size: MENU_BAR_LABEL_FONT_SIZE, weight: .semibold))
    }

    private var logo: some View {
        HStack(spacing: 2) {
            BrandLogoView(logo: entry.account.provider.logo)
            if entry.showsLabelWithLogo { labelText }
        }
    }

    @ViewBuilder private var resetText: some View {
        if let reset = compactResetText(chosen?.resetsAt) {
            Text(reset).font(.system(size: 11)).foregroundStyle(.secondary)
        }
    }

    /// The number turns amber, then red, as the limit gets close: the same colors as the panel.
    private func percent(_ window: UsageWindow?, size: CGFloat, weight: Font.Weight) -> some View {
        Text(percentText(window?.percent))
            .font(.system(size: size, weight: weight))
            .foregroundStyle(warningColor(window?.percent) ?? .primary)
    }
}
