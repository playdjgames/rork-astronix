import SwiftUI

/// Animated deep-space backdrop shared by every non-gameplay screen.
struct StarfieldBackdrop: View {
    var showSwarm: Bool = true
    var dimmed: Bool = false

    @State private var drift: CGFloat = 0

    var body: some View {
        ZStack {
            Theme.void

            // A `.fill` image reports a layout size wider than the screen, which
            // would stretch every parent stack and shove screen content off the
            // right edge. `Color` anchors the real size; the art rides in an
            // overlay and is clipped to it.
            Color.clear
                .overlay {
                    if UIImage(named: GameScene.backdropAsset) != nil {
                        Image(GameScene.backdropAsset)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .allowsHitTesting(false)
                            .opacity(dimmed ? 0.35 : 0.72)
                    } else {
                        RadialGradient(
                            colors: [Theme.greenDim.opacity(0.28), Theme.void],
                            center: .top,
                            startRadius: 30,
                            endRadius: 600
                        )
                    }
                }
                .clipped()

            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                Canvas { ctx, size in
                    drawStars(ctx: ctx, size: size, time: t)
                    if showSwarm { drawSwarm(ctx: ctx, size: size, time: t) }
                }
            }
            .opacity(dimmed ? 0.5 : 1)

            LinearGradient(
                colors: [Theme.void.opacity(dimmed ? 0.75 : 0.1), Theme.void.opacity(dimmed ? 0.9 : 0.65)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func drawStars(ctx: GraphicsContext, size: CGSize, time: TimeInterval) {
        var generator = SeededRandom(seed: 7)
        for i in 0..<120 {
            let baseX = CGFloat(generator.next()) * size.width
            let baseY = CGFloat(generator.next()) * size.height
            let speed = 8 + CGFloat(generator.next()) * 26
            let y = (baseY + CGFloat(time) * speed).truncatingRemainder(dividingBy: size.height + 10)
            let radius = 0.6 + CGFloat(generator.next()) * 1.5
            let twinkle = 0.35 + 0.5 * abs(sin(time * 1.6 + Double(i)))
            let color = i % 7 == 0 ? Theme.green : Color.white
            ctx.fill(
                Path(ellipseIn: CGRect(x: baseX, y: y, width: radius * 2, height: radius * 2)),
                with: .color(color.opacity(twinkle * 0.8))
            )
        }
    }

    /// Organic spiral swarm looming in the upper third of menu screens.
    private func drawSwarm(ctx: GraphicsContext, size: CGSize, time: TimeInterval) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.17)
        let count = 46
        for i in 0..<count {
            let t = Double(i) / Double(count - 1)
            let angle = t * .pi * 3.4 - .pi / 2 + time * 0.16
            let radius = 18 + t * min(size.width * 0.46, 210)
            let wobble = sin(time * 1.1 + Double(i) * 0.6) * 5
            let x = center.x + CGFloat(cos(angle)) * CGFloat(radius) + CGFloat(wobble)
            let y = center.y + CGFloat(sin(angle)) * CGFloat(radius) * 0.55 + CGFloat(wobble * 0.4)
            let shipSize: CGFloat = 7 + CGFloat(t) * 7

            var body = Path()
            body.move(to: CGPoint(x: x, y: y - shipSize * 0.5))
            body.addLine(to: CGPoint(x: x + shipSize * 0.55, y: y + shipSize * 0.35))
            body.addLine(to: CGPoint(x: x, y: y + shipSize * 0.12))
            body.addLine(to: CGPoint(x: x - shipSize * 0.55, y: y + shipSize * 0.35))
            body.closeSubpath()

            let pulse = 0.45 + 0.4 * abs(sin(time * 2 + Double(i) * 0.5))
            ctx.fill(body, with: .color(Theme.greenDim.opacity(0.55)))
            ctx.stroke(body, with: .color(Theme.green.opacity(0.75)), lineWidth: 1)
            ctx.fill(
                Path(ellipseIn: CGRect(x: x - 1.8, y: y - 1.8, width: 3.6, height: 3.6)),
                with: .color(Theme.amber.opacity(pulse))
            )
        }
    }
}

/// Deterministic pseudo-random source so the starfield stays stable across frames.
private struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed &* 6364136223846793005 &+ 1442695040888963407 }

    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double((state >> 33) & 0xFFFFFF) / Double(0xFFFFFF)
    }
}

/// The player's hero ship drawn in SwiftUI for the menu foreground, hangar, and preview.
struct HeroShip: View {
    var skin: ShipSkin = ShipSkins.vanguard

    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let bob = sin(t * 1.4) * 6
            let flame = 0.7 + 0.3 * abs(sin(t * 12))

            ZStack {
                Canvas { ctx, size in
                    let w = size.width
                    let h = size.height
                    let cx = w / 2
                    let cy = h * 0.42

                    var hull = Path()
                    let pts: [(CGFloat, CGFloat)] = [
                        (0, -0.50), (0.11, -0.14), (0.20, -0.10), (0.50, 0.16),
                        (0.36, 0.32), (0.13, 0.22), (0.07, 0.40), (0, 0.30),
                        (-0.07, 0.40), (-0.13, 0.22), (-0.36, 0.32), (-0.50, 0.16),
                        (-0.20, -0.10), (-0.11, -0.14),
                    ]
                    for (i, p) in pts.enumerated() {
                        let point = CGPoint(x: cx + p.0 * w * 0.75, y: cy + p.1 * h * 0.8)
                        if i == 0 { hull.move(to: point) } else { hull.addLine(to: point) }
                    }
                    hull.closeSubpath()

                    ctx.fill(hull, with: .color(skin.hullFill))
                    ctx.stroke(hull, with: .color(skin.accent), lineWidth: 2)

                    ctx.fill(
                        Path(ellipseIn: CGRect(x: cx - 5, y: cy - 4, width: 10, height: 10)),
                        with: .color(skin.core)
                    )

                    for side in [-1.0, 1.0] {
                        let x = cx + CGFloat(side) * w * 0.1
                        let top = cy + h * 0.28
                        var plume = Path()
                        plume.move(to: CGPoint(x: x - 7, y: top))
                        plume.addLine(to: CGPoint(x: x, y: top + h * 0.55 * flame))
                        plume.addLine(to: CGPoint(x: x + 7, y: top))
                        plume.closeSubpath()
                        ctx.fill(
                            plume,
                            with: .linearGradient(
                                Gradient(colors: [skin.thruster, skin.thruster.opacity(0)]),
                                startPoint: CGPoint(x: x, y: top),
                                endPoint: CGPoint(x: x, y: top + h * 0.55)
                            )
                        )
                    }
                }
                .blur(radius: 0.4)
                .shadow(color: skin.accent.opacity(0.7), radius: 22)
            }
            .offset(y: bob)
        }
        .accessibilityHidden(true)
    }
}
