import SwiftUI
import ValorantCore

extension View {
    /// Small uppercase label above a title or value.
    func eyebrow(_ color: Color = Theme.textDim) -> some View {
        font(Theme.eyebrow)
            .tracking(Theme.eyebrowTracking)
            .textCase(.uppercase)
            .foregroundStyle(color)
    }

    /// Solid card on the ground with a hairline edge; no shadow, no glass.
    func galleryCard(radius: CGFloat = Theme.cardRadius) -> some View {
        background(Theme.surface, in: .rect(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Theme.hairline, lineWidth: 1))
    }

    /// Content develops into place: from soft and slightly low to sharp.
    func develop(delay: Double = 0) -> some View {
        modifier(Develop(delay: delay))
    }

    func hairlineBelow() -> some View {
        overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
    }
}

private struct Develop: ViewModifier {
    let delay: Double
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .blur(radius: shown || reduceMotion ? 0 : 6)
            .offset(y: shown || reduceMotion ? 0 : 8)
            .scaleEffect(shown || reduceMotion ? 1 : 0.97)
            .onAppear {
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .timingCurve(0.22, 1, 0.36, 1, duration: 0.56).delay(delay)) {
                    shown = true
                }
            }
    }
}

/// Loading placeholder shaped like the content it stands in for; the only looping motion in the app.
struct Skeleton: View {
    var radius: CGFloat = Theme.cardRadius
    @State private var phase: CGFloat = -1

    var body: some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(Theme.surface)
            .overlay {
                GeometryReader { proxy in
                    LinearGradient(colors: [.clear, Theme.text.opacity(0.07), .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: proxy.size.width * 0.6)
                        .offset(x: phase * proxy.size.width * 1.3)
                }
                .clipShape(.rect(cornerRadius: radius))
            }
            .onAppear {
                withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) { phase = 1.1 }
            }
            .accessibilityHidden(true)
    }
}

/// The wishlist toggle on store cards and rows: an outline until it is on, then a red heart that pops with a burst.
struct HeartButton: View {
    let isOn: Bool
    var size: CGFloat = 18
    let action: () -> Void
    @State private var burst = 0

    var body: some View {
        Button {
            if !isOn { burst += 1 }
            withAnimation(.easeOut(duration: 0.16)) { action() }
        } label: {
            ZStack {
                HeartBurst(trigger: burst)
                Image(systemName: isOn ? "heart.fill" : "heart")
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(isOn ? Theme.heart : Theme.textDim)
                    .keyframeAnimator(initialValue: 1.0, trigger: burst) { view, scale in
                        view.scaleEffect(scale)
                    } keyframes: { _ in
                        KeyframeTrack {
                            LinearKeyframe(0, duration: 0.18)
                            CubicKeyframe(1.25, duration: 0.26)
                            CubicKeyframe(1, duration: 0.3)
                        }
                    }
            }
            .frame(width: 44, height: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: burst)
        .accessibilityLabel(isOn ? "Remove from wishlist" : "Add to wishlist")
    }
}

private struct HeartBurst: View {
    let trigger: Int

    private struct Frame {
        var ring: CGFloat = 0.15
        var ringWidth: CGFloat = 17
        var ringOpacity: Double = 0
        var dots: CGFloat = 0.55
        var dotsOpacity: Double = 0
    }

    private static let dotColors: [Color] = [
        Color(rgbaHex: "F48EA7"), Color(rgbaHex: "91D2FA"), Color(rgbaHex: "8CE8C3"), Color(rgbaHex: "F5A524"),
        Color(rgbaHex: "CC8EF5"), Color(rgbaHex: "E5484D"), Color(rgbaHex: "9FC7FA"),
    ]

    var body: some View {
        Color.clear
            .frame(width: 44, height: 44)
            .keyframeAnimator(initialValue: Frame(), trigger: trigger) { _, frame in
                ZStack {
                    Circle()
                        .strokeBorder(Theme.heart, lineWidth: max(frame.ringWidth, 0.01))
                        .frame(width: 34, height: 34)
                        .scaleEffect(frame.ring)
                        .opacity(frame.ringOpacity)
                    ForEach(0..<7, id: \.self) { index in
                        let angle = Angle.degrees(Double(index) / 7 * 360 - 90)
                        Circle()
                            .fill(Self.dotColors[index])
                            .frame(width: 4, height: 4)
                            .offset(x: cos(angle.radians) * 20 * frame.dots, y: sin(angle.radians) * 20 * frame.dots)
                            .opacity(frame.dotsOpacity)
                    }
                }
            } keyframes: { _ in
                KeyframeTrack(\.ring) {
                    LinearKeyframe(0.15, duration: 0.01)
                    CubicKeyframe(1, duration: 0.22)
                    CubicKeyframe(1.12, duration: 0.33)
                }
                KeyframeTrack(\.ringWidth) {
                    LinearKeyframe(17, duration: 0.23)
                    CubicKeyframe(2, duration: 0.2)
                    CubicKeyframe(0, duration: 0.13)
                }
                KeyframeTrack(\.ringOpacity) {
                    LinearKeyframe(1, duration: 0.01)
                    LinearKeyframe(1, duration: 0.42)
                    LinearKeyframe(0, duration: 0.13)
                }
                KeyframeTrack(\.dots) {
                    LinearKeyframe(0.55, duration: 0.2)
                    CubicKeyframe(1.3, duration: 0.62)
                }
                KeyframeTrack(\.dotsOpacity) {
                    LinearKeyframe(0, duration: 0.2)
                    LinearKeyframe(1, duration: 0.08)
                    LinearKeyframe(1, duration: 0.36)
                    LinearKeyframe(0, duration: 0.18)
                }
            }
            .allowsHitTesting(false)
    }
}

/// HH:MM:SS to a deadline, digits rolling as they change.
struct RollingCountdown: View {
    let end: Date
    var font: Font = .system(size: 15, weight: .semibold).monospacedDigit()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, Int(end.timeIntervalSince(context.date)))
            Text(String(format: "%02d:%02d:%02d", left / 3600, left % 3600 / 60, left % 60))
                .font(font)
                .foregroundStyle(Theme.text)
                .contentTransition(.numericText(countsDown: true))
                .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.28), value: left)
        }
    }
}

/// "9 days", "5 hrs", "40 min": how long something has left, in its largest unit.
func timeLeft(until end: Date, from now: Date = .now) -> String {
    let seconds = max(0, end.timeIntervalSince(now))
    let days = Int(seconds / 86_400)
    if days >= 1 { return days == 1 ? "1 day" : "\(days) days" }
    let hours = Int(seconds / 3600)
    if hours >= 1 { return hours == 1 ? "1 hr" : "\(hours) hrs" }
    return "\(max(1, Int(seconds / 60))) min"
}

/// VP icon and amount, the way prices read across the Gallery screens.
struct VPPrice: View {
    let amount: Int
    var size: CGFloat = 15
    var original: Int?

    var body: some View {
        HStack(spacing: 6) {
            RemoteImage(url: CurrencyIcon.url(Currency.vp))
                .frame(width: size, height: size)
            Text(amount, format: .number)
                .font(.system(size: size, weight: .semibold).monospacedDigit())
            if let original, original != amount {
                Text(original, format: .number)
                    .font(.system(size: size * 0.72, weight: .medium).monospacedDigit())
                    .strikethrough()
                    .foregroundStyle(Theme.textDim)
            }
        }
        .foregroundStyle(Theme.text)
    }
}
