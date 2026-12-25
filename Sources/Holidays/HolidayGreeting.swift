import SwiftUI

/// The gift, on a frosted card floating in front of Settings. Opening it lets out the bunny, who bows and says thank you.
struct HolidayGreeting: View {
    let holiday: Holiday
    let onOpen: () -> Void
    let onClose: () -> Void
    /// Kept, because a sound that nothing holds on to stops playing.
    private static let CHIME = Bundle.main.url(forResource: "gift", withExtension: "wav", subdirectory: "Holidays")
        .flatMap { NSSound(contentsOf: $0, byReference: true) }
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var openedAt: Date?
    @State private var hasSettled = false

    private var isOpen: Bool { openedAt != nil }

    var body: some View {
        ZStack {
            Color.black.opacity(0.25)
            if isOpen { HolidayBackdrop(holiday: holiday).transition(.opacity.animation(.easeOut(duration: 0.8))) }
            card
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var card: some View {
        VStack(spacing: 20) {
            stage
            words
            Button(isOpen ? "Close" : "Open Gift") { isOpen ? onClose() : open() }
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
        }
        .padding(28)
        .frame(width: 380)
        .background {
            let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
            shape.fill(.regularMaterial)
                .overlay(shape.strokeBorder(.primary.opacity(0.1)))
                .shadow(color: .black.opacity(0.3), radius: 30, y: 12)
        }
        // Escape closes the card, even before the gift is opened.
        .background(Button("Close", action: onClose).keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true))
    }

    private var stage: some View {
        TimelineView(.animation(paused: !isOpen || hasSettled)) { timeline in
            GiftStage(holiday: holiday, opening: openedAt.map {
                GiftOpening(at: hasSettled || reducesMotion ? GiftOpening.DURATION : timeline.date.timeIntervalSince($0))
            })
        }
        .accessibilityHidden(true)
    }

    private var words: some View {
        VStack(spacing: 6) {
            Text(isOpen ? holiday.greeting : "Menuki has a gift for you")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .accessibilityAddTraits(.isHeader)
            Text(isOpen ? holiday.thanks : "A little something for the holidays.")
                .font(.system(size: 13)).foregroundStyle(.secondary)
        }
        .id(isOpen)
        .transition(.opacity)
    }

    private func open() {
        withAnimation(.easeOut(duration: 0.25)) { openedAt = .now }
        onOpen()
        Self.CHIME?.play()
        Task {
            try? await Task.sleep(for: .seconds(GiftOpening.DURATION))
            hasSettled = true
        }
    }
}

private struct GiftStage: View {
    let holiday: Holiday
    /// Nil while the gift is wrapped.
    let opening: GiftOpening?
    private let scale: CGFloat = 3
    /// The lid covers the box's open top.
    private var lidHeight: CGFloat { 21 * scale }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Under the bunny once it's off, so it never covers the face.
            SpriteView(sprite: Sprite.lid, scale: scale)
                .offset(y: -lidHeight)
                .rotationEffect(.degrees(opening?.lidAngle ?? 0), anchor: .leading)
                .offset(x: opening?.lidX ?? 0, y: opening?.lidY ?? 0)
                .opacity(opening?.lidOpacity ?? 1)
                .zIndex(opening == nil ? 1 : 0)
            if let opening, opening.isBunnyOut {
                SpriteView(sprite: Sprite.bunny(opening.pose, for: holiday), scale: scale)
                    .scaleEffect(opening.bunnyScale, anchor: .bottom)
                    .offset(y: opening.bunnyOffset)
            }
            SpriteView(sprite: Sprite.box, scale: scale)
                .opacity(opening?.boxOpacity ?? 1)
        }
        .frame(height: 144, alignment: .bottom)
    }
}
