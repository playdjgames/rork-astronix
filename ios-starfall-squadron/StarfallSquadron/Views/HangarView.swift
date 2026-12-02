import SwiftUI

/// The pilot's hangar: buy and equip starfighter hulls, then browse the
/// paint schemes unlocked at lifetime fleet-score milestones.
/// Hulls are purchased with credits earned from completed runs.
struct HangarView: View {
    @Environment(GameStore.self) private var store

    var onClose: () -> Void

    @State private var hasAppeared = false

    var body: some View {
        ZStack {
            StarfieldBackdrop(showSwarm: false, dimmed: true)

            VStack(spacing: 0) {
                header

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        sectionLabel("PERMANENT UPGRADES", subtitle: "STACKS WITH EVERY HULL")

                        UpgradeRow(
                            title: "FIRE RATE",
                            icon: "bolt.fill",
                            level: store.fireUpgradeLevel,
                            maxLevel: 8,
                            cost: store.fireUpgradeCost(),
                            bonusText: "-6% COOLDOWN PER LEVEL"
                        ) { store.purchaseFireUpgrade() }

                        UpgradeRow(
                            title: "BOLT DAMAGE",
                            icon: "flame.fill",
                            level: store.damageUpgradeLevel,
                            maxLevel: 6,
                            cost: store.damageUpgradeCost(),
                            bonusText: "+1 BOLT DAMAGE PER LEVEL"
                        ) { store.purchaseDamageUpgrade() }

                        UpgradeRow(
                            title: "BONUS LIVES",
                            icon: "plus.square.fill.on.square.fill",
                            level: store.livesUpgradeLevel,
                            maxLevel: 3,
                            cost: store.livesUpgradeCost(),
                            bonusText: "+1 STARTING LIFE PER LEVEL"
                        ) { store.purchaseLivesUpgrade() }

                        sectionLabel("STARFIGHTERS", subtitle: "EARN CREDITS ON EVERY RUN")
                        ForEach(ShipClasses.all) { ship in
                            ShipCard(ship: ship, previewSkin: store.equippedSkin)
                        }

                        sectionLabel("PAINT SCHEMES", subtitle: "UNLOCKED BY FLEET SCORE")
                        nextUnlockPanel
                        ForEach(ShipSkins.all) { skin in
                            SkinCard(
                                skin: skin,
                                isEquipped: store.equippedSkinID == skin.id,
                                isUnlocked: store.isUnlocked(skin),
                                careerScore: store.careerScore
                            ) {
                                select(skin)
                            }
                        }
                    }
                    .screenColumn()
                    .padding(.top, 6)
                    .padding(.bottom, 24)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .statusBarHidden(false)
        .opacity(hasAppeared ? 1 : 0)
        .onAppear {
            withAnimation(.easeOut(duration: 0.3)) { hasAppeared = true }
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            HStack {
                CloseChip(action: onClose)
                Spacer(minLength: 0)
            }
            .screenColumn()

            Text("SHIP HANGAR")
                .font(Theme.display(34))
                .tracking(3)
                .foregroundStyle(
                    LinearGradient(colors: [.white, Theme.green], startPoint: .top, endPoint: .bottom)
                )
                .neonGlow(Theme.green, radius: 14)

            Text("CREDITS  \(store.credits.formatted())")
                .font(Theme.mono(17, weight: .heavy))
                .tracking(1.6)
                .foregroundStyle(Theme.amber)
                .neonGlow(Theme.amber, radius: 8)

            Text("FLEET SCORE  \(store.careerScore.formatted())")
                .font(Theme.mono(12, weight: .heavy))
                .tracking(1.6)
                .foregroundStyle(Theme.green.opacity(0.7))
        }
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    private func sectionLabel(_ title: String, subtitle: String) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(Theme.label(14))
                .tracking(3)
                .foregroundStyle(.white.opacity(0.85))
            Text(subtitle)
                .font(Theme.label(9, weight: .semibold))
                .tracking(2)
                .foregroundStyle(Theme.green.opacity(0.55))
        }
        .padding(.top, 8)
    }

    /// Progress toward the next skin, hidden once every paint scheme is earned.
    @ViewBuilder
    private var nextUnlockPanel: some View {
        if let next = ShipSkins.nextLocked(careerScore: store.careerScore) {
            let progress = min(1, Double(store.careerScore) / Double(next.unlockScore))
            GlowPanel(tint: next.accent) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("NEXT UNLOCK")
                            .font(Theme.label(12))
                            .tracking(2)
                            .foregroundStyle(next.accent.opacity(0.9))
                        Spacer()
                        Text("\(store.careerScore.formatted()) / \(next.unlockScore.formatted())")
                            .font(Theme.mono(12, weight: .heavy))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.surface.opacity(0.9))
                            Capsule()
                                .fill(LinearGradient(colors: [next.accent, next.accent.opacity(0.6)], startPoint: .leading, endPoint: .trailing))
                                .frame(width: max(6, geo.size.width * progress))
                                .animation(.spring(response: 0.8, dampingFraction: 0.85), value: store.careerScore)
                        }
                    }
                    .frame(height: 9)
                }
                .padding(14)
            }
        }
    }

    private func select(_ skin: ShipSkin) {
        guard store.isUnlocked(skin) else {
            Haptics.warning()
            return
        }
        guard store.equippedSkinID != skin.id else { return }
        Haptics.success()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            store.equip(skin)
        }
    }
}

/// One permanent-upgrade purchase row: icon, name, level, next cost, and an
/// UPGRADE pill. A denied purchase shakes the row like the ship cards.
private struct UpgradeRow: View {
    @Environment(GameStore.self) private var store

    let title: String
    let icon: String
    let level: Int
    let maxLevel: Int
    let cost: Int
    let bonusText: String
    let purchase: () -> Bool

    @State private var isPressed = false
    @State private var deniedCount = 0

    private var isMaxed: Bool { level >= maxLevel }
    private var isAffordable: Bool { store.credits >= cost }

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .black))
                    .foregroundStyle(Theme.green)
                    .neonGlow(Theme.green, radius: 6, intensity: 0.6)
                    .frame(width: 40, height: 40)
                    .background {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Theme.ink.opacity(0.85))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Theme.green.opacity(0.4), lineWidth: 1.2)
                    }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 7) {
                        Text(title)
                            .font(Theme.display(17))
                            .tracking(1.4)
                            .foregroundStyle(Color.white)
                        Text("LVL \(level)/\(maxLevel)")
                            .font(Theme.mono(12, weight: .heavy))
                            .foregroundStyle(Theme.amber)
                    }
                    Text(bonusText)
                        .font(Theme.label(9, weight: .semibold))
                        .tracking(1.4)
                        .foregroundStyle(.white.opacity(0.45))
                }

                Spacer(minLength: 8)

                upgradePill
                    .scaleEffect(isPressed ? 0.96 : 1)
            }
            .padding(12)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.surface.opacity(0.65))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Theme.green.opacity(0.35), lineWidth: 1.2)
            }
            .scaleEffect(1)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in withAnimation(.easeOut(duration: 0.1)) { isPressed = true } }
                .onEnded { _ in withAnimation(.easeOut(duration: 0.2)) { isPressed = false } }
        )
        .modifier(ShakeEffect(animatableData: CGFloat(deniedCount)))
        .animation(.easeOut(duration: 0.45), value: deniedCount)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var upgradePill: some View {
        if isMaxed {
            Text("MAX")
                .font(Theme.label(13))
                .tracking(1.6)
                .foregroundStyle(Theme.green)
                .frame(minWidth: 86, minHeight: 34)
                .background { Capsule().fill(Theme.ink.opacity(0.8)) }
                .overlay { Capsule().strokeBorder(Theme.green.opacity(0.7), lineWidth: 1.4) }
        } else {
            HStack(spacing: 6) {
                Image(systemName: "coins")
                Text(cost.formatted())
                    .font(Theme.mono(13, weight: .heavy))
            }
            .font(Theme.label(13))
            .tracking(1.2)
            .foregroundStyle(isAffordable ? Theme.void : .white.opacity(0.4))
            .frame(minWidth: 86, minHeight: 34)
            .background {
                Capsule().fill(isAffordable ? AnyShapeStyle(Theme.green) : AnyShapeStyle(Theme.ink.opacity(0.9)))
            }
            .overlay {
                if isAffordable {
                    Capsule().strokeBorder(Theme.green.opacity(0.8), lineWidth: 1.4)
                }
            }
            .shadow(color: isAffordable ? Theme.green.opacity(0.45) : .clear, radius: 10)
        }
    }

    private func action() {
        guard !isMaxed else {
            Haptics.warning()
            deniedCount += 1
            return
        }
        if purchase() {
            Haptics.success()
            AudioEngine.shared.play(.powerUp)
        } else {
            Haptics.warning()
            deniedCount += 1
        }
    }

    private var accessibilityText: String {
        if isMaxed { return "\(title), maximum level \(maxLevel)" }
        if isAffordable { return "\(title), level \(level) of \(maxLevel). Upgrade for \(cost.formatted()) credits." }
        return "\(title), level \(level) of \(maxLevel). Need \(cost - store.credits) more credits to upgrade."
    }
}

/// One purchasable hull in the hangar roster. Buy / equip is handled right
/// here so a denied purchase can shake the card in place.
private struct ShipCard: View {
    @Environment(GameStore.self) private var store

    let ship: ShipClass
    let previewSkin: ShipSkin

    @State private var isPressed = false
    @State private var deniedCount = 0

    private var isOwned: Bool { store.isOwned(ship) }
    private var isEquipped: Bool { store.equippedShipID == ship.id }
    private var isAffordable: Bool { store.canAfford(ship) }

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: 14) {
                HeroShip(skin: previewSkin)
                    .frame(width: 74, height: 88)
                    .opacity(isOwned ? 1 : 0.35)
                    .saturation(isOwned ? 1 : 0.15)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(ship.name)
                            .font(Theme.display(21))
                            .tracking(1.6)
                            .foregroundStyle(isOwned ? Color.white : .white.opacity(0.5))
                        if isEquipped {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 15, weight: .black))
                                .foregroundStyle(Theme.green)
                                .neonGlow(Theme.green, radius: 6, intensity: 0.7)
                        }
                    }

                    Text(ship.blurb)
                        .font(Theme.label(12, weight: .semibold))
                        .foregroundStyle(.white.opacity(isOwned ? 0.6 : 0.4))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)

                    statChips

                    actionPill
                }

                Spacer(minLength: 0)
            }
            .padding(12)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.surface.opacity(isEquipped ? 0.9 : 0.65))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(
                        isEquipped ? Theme.green.opacity(0.9) : ship.accent.opacity(isOwned ? 0.4 : isAffordable ? 0.55 : 0.25),
                        lineWidth: isEquipped ? 1.8 : 1.2
                    )
            }
            .shadow(color: isEquipped ? Theme.green.opacity(0.4) : .clear, radius: 14)
            .scaleEffect(isPressed ? 0.98 : 1)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in withAnimation(.easeOut(duration: 0.1)) { isPressed = true } }
                .onEnded { _ in withAnimation(.easeOut(duration: 0.2)) { isPressed = false } }
        )
        .modifier(ShakeEffect(animatableData: CGFloat(deniedCount)))
        .animation(.easeOut(duration: 0.45), value: deniedCount)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var statChips: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 5) {
            ForEach(Array(ship.statChips.enumerated()), id: \.offset) { _, chip in
                HStack(spacing: 3) {
                    Text(chip.label)
                        .foregroundStyle(.white.opacity(0.45))
                    Text(chip.value)
                        .foregroundStyle(chip.isBoosted ? Theme.amber : .white.opacity(0.75))
                }
                .font(Theme.label(10))
                .tracking(0.6)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .frame(maxWidth: .infinity)
                .background(Capsule().fill(Theme.ink.opacity(0.8)))
            }
        }
    }

    @ViewBuilder
    private var actionPill: some View {
        if isEquipped {
            pillLabel {
                Image(systemName: "checkmark")
                Text("EQUIPPED")
            }
            .foregroundStyle(Theme.green)
            .overlay {
                Capsule().strokeBorder(Theme.green.opacity(0.7), lineWidth: 1.4)
            }
        } else if isOwned {
            pillLabel {
                Image(systemName: "arrow.triangle.swap")
                Text("EQUIP")
            }
            .foregroundStyle(ship.accent)
            .overlay {
                Capsule().strokeBorder(ship.accent.opacity(0.6), lineWidth: 1.4)
            }
        } else {
            pillLabel {
                Image(systemName: "coins")
                Text(isAffordable ? "BUY · \(ship.price.formatted())" : "NEED \(max(0, ship.price - store.credits).formatted()) MORE")
            }
            .foregroundStyle(isAffordable ? Theme.void : .white.opacity(0.4))
            .background {
                Capsule().fill(isAffordable ? AnyShapeStyle(ship.accent) : AnyShapeStyle(Theme.ink.opacity(0.9)))
            }
            .overlay {
                if isAffordable {
                    Capsule().strokeBorder(ship.accent.opacity(0.8), lineWidth: 1.4)
                }
            }
            .shadow(color: isAffordable ? ship.accent.opacity(0.45) : .clear, radius: 10)
        }
    }

    private func pillLabel<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 6) {
            content()
        }
        .font(Theme.label(13))
        .tracking(1.6)
        .frame(maxWidth: .infinity)
        .frame(height: 34)
        .background {
            if isEquipped || isOwned {
                Capsule().fill(Theme.ink.opacity(0.8))
            }
        }
    }

    private func action() {
        if isOwned {
            guard !isEquipped else { return }
            Haptics.success()
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                store.equipShip(ship)
            }
        } else if store.purchase(ship) {
            Haptics.success()
            AudioEngine.shared.play(.powerUp)
        } else {
            Haptics.warning()
            deniedCount += 1
        }
    }

    private var accessibilityText: String {
        if isEquipped { return "\(ship.name), equipped" }
        if isOwned { return "\(ship.name), tap to equip" }
        if isAffordable { return "\(ship.name), buy for \(ship.price.formatted()) credits" }
        return "\(ship.name), locked. Earn \(ship.price - store.credits) more credits."
    }
}

/// Horizontal shake used to deny a purchase the pilot cannot afford.
private struct ShakeEffect: GeometryEffect {
    var travel: CGFloat = 7
    var shakes: CGFloat = 3
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(
            CGAffineTransform(translationX: travel * sin(animatableData * .pi * shakes * 2), y: 0)
        )
    }
}

/// One row in the paint-scheme roster: ship preview, name, lore, and lock state.
private struct SkinCard: View {
    let skin: ShipSkin
    let isEquipped: Bool
    let isUnlocked: Bool
    let careerScore: Int
    var action: () -> Void

    @State private var isPressed = false

    private var progress: Double {
        min(1, Double(careerScore) / Double(skin.unlockScore))
    }

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: 14) {
                HeroShip(skin: skin)
                    .frame(width: 74, height: 88)
                    .opacity(isUnlocked ? 1 : 0.32)
                    .saturation(isUnlocked ? 1 : 0.1)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text(skin.name)
                            .font(Theme.display(21))
                            .tracking(1.6)
                            .foregroundStyle(isUnlocked ? Color.white : .white.opacity(0.45))
                        if isEquipped {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 15, weight: .black))
                                .foregroundStyle(Theme.green)
                                .neonGlow(Theme.green, radius: 6, intensity: 0.7)
                        }
                    }

                    Text(skin.blurb)
                        .font(Theme.label(12, weight: .semibold))
                        .foregroundStyle(.white.opacity(isUnlocked ? 0.6 : 0.35))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)

                    lockState
                }

                Spacer(minLength: 0)
            }
            .padding(12)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.surface.opacity(isEquipped ? 0.9 : 0.65))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(
                        isEquipped ? Theme.green.opacity(0.9) : skin.accent.opacity(isUnlocked ? 0.4 : 0.2),
                        lineWidth: isEquipped ? 1.8 : 1.2
                    )
            }
            .shadow(color: isEquipped ? Theme.green.opacity(0.4) : .clear, radius: 14)
            .scaleEffect(isPressed ? 0.98 : 1)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in withAnimation(.easeOut(duration: 0.1)) { isPressed = true } }
                .onEnded { _ in withAnimation(.easeOut(duration: 0.2)) { isPressed = false } }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var lockState: some View {
        if isUnlocked {
            Text(isEquipped ? "EQUIPPED" : "TAP TO EQUIP")
                .font(Theme.label(12))
                .tracking(1.8)
                .foregroundStyle(isEquipped ? Theme.green : skin.accent.opacity(0.95))
        } else {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10, weight: .black))
                    Text("UNLOCK AT \(skin.unlockScore.formatted())")
                        .font(Theme.label(11))
                        .tracking(1.2)
                }
                .foregroundStyle(Theme.amber.opacity(0.85))

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.ink)
                        Capsule()
                            .fill(LinearGradient(colors: [skin.accent.opacity(0.9), skin.accent.opacity(0.4)], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(4, geo.size.width * progress))
                    }
                }
                .frame(height: 5)
            }
            .padding(.top, 2)
        }
    }

    private var accessibilityText: String {
        if isEquipped { return "\(skin.name), equipped" }
        if isUnlocked { return "\(skin.name), tap to equip" }
        return "\(skin.name), locked. Reach \(skin.unlockScore.formatted()) fleet score."
    }
}
