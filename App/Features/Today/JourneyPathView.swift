import SwiftUI
import UIKit
import UnstuffCore

/// Duolingo-inspired scrollable winding 30-day S-curve Journey Path.
/// Visualizes every day across 4 weekly chapters, completed photo memories,
/// Today's pulsing active node with Kip cheering beside it, and Shell Upgrade milestone chests.
struct JourneyPathView: View {
    let currentDay: Int
    let mode: ChallengeMode
    let clearedDays: Set<Int>
    let skippedDays: Set<Int>
    let itemsByDay: [Int: [DeclutteredItem]]
    let currentShell: KipShellStage
    var isPro: Bool = true
    let onStartToday: () -> Void
    var onRequestPro: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @State private var inspectedDay: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("YOUR 30-DAY PATH")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(UnstuffTheme.coral)
                    Text("Scroll to see Kip's shell milestones")
                        .font(.footnote)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                }
                Spacer()
                Text("\(clearedDays.count)/30")
                    .font(.system(.footnote, design: .rounded, weight: .heavy))
                    .monospacedDigit()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(UnstuffTheme.sage.opacity(0.16), in: Capsule())
                    .foregroundStyle(UnstuffTheme.sage)
            }

            ForEach(WeekChapter.allCases) { chapter in
                VStack(spacing: 14) {
                    chapterBanner(chapter)

                    VStack(spacing: 10) {
                        ForEach(Array(chapter.dayRange), id: \.self) { day in
                            let xOffset = windingOffset(forDay: day)
                            VStack(spacing: 6) {
                                dayNodeRow(day: day, xOffset: xOffset)
                                    .id("day-\(day)")

                                // Shell upgrade milestone chest banner at Days 5, 12, 20, 30
                                if let milestone = shellMilestone(forDay: day) {
                                    shellMilestoneCard(shell: milestone, unlocked: clearedDays.count >= day)
                                        .padding(.top, 4)
                                }
                            }
                        }
                    }
                }
            }
        }
        .sheet(item: Binding(
            get: { inspectedDay.map { DaySelection(day: $0) } },
            set: { inspectedDay = $0?.day }
        )) { selection in
            dayMemorySheet(forDay: selection.day)
                .presentationDetents([.medium])
        }
    }

    private struct DaySelection: Identifiable {
        let day: Int
        var id: Int { day }
    }

    private func windingOffset(forDay day: Int) -> CGFloat {
        CGFloat(sin(Double(day - 1) * 0.92) * 64.0)
    }

    private func shellMilestone(forDay day: Int) -> KipShellStage? {
        switch day {
        case 5: .shoebox
        case 12: .wovenBasket
        case 20: .terracottaBowl
        case 30: .liquidGlass
        default: nil
        }
    }

    // MARK: - Weekly Chapter Header

    private func chapterBanner(_ chapter: WeekChapter) -> some View {
        let daysInChapter = Array(chapter.dayRange)
        let doneInChapter = daysInChapter.filter { clearedDays.contains($0) }.count

        return SolidContentCard(cornerRadius: 18, padding: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(chapter.title.uppercased())
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(UnstuffTheme.coral)
                    Text(chapter.subtitle)
                        .font(.caption)
                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                }
                Spacer()
                Text("\(doneInChapter)/\(daysInChapter.count)")
                    .font(.system(.caption, design: .rounded, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(doneInChapter == daysInChapter.count ? UnstuffTheme.sage : UnstuffTheme.ink(for: colorScheme))
            }
        }
    }

    // MARK: - Individual Winding Day Node

    private func dayNodeRow(day: Int, xOffset: CGFloat) -> some View {
        let isToday = day == min(currentDay, 30)
        let isCleared = clearedDays.contains(day)
        let isSkipped = skippedDays.contains(day)
        let dayItems = itemsByDay[day] ?? []
        let thumbData = dayItems.first?.thumbnailData

        return HStack {
            Spacer(minLength: 0)

            HStack(spacing: 12) {
                // Mini Kip cheering right beside Today's node when winding right
                if isToday && xOffset >= 0 {
                    KipMascotView(shell: currentShell, mood: isCleared ? .zen : .eager, size: 54, interactive: false)
                }

                Button {
                    HapticsAndAudio.shared.playTap()
                    if isToday && !isCleared {
                        onStartToday()
                    } else if !dayItems.isEmpty || isCleared || isSkipped {
                        inspectedDay = day
                    }
                } label: {
                    VStack(spacing: 5) {
                        ZStack {
                            // Subtle glowing halo on Today's active node
                            if isToday {
                                Circle()
                                    .stroke(UnstuffTheme.coral.opacity(0.32), lineWidth: 6)
                                    .frame(width: 72, height: 72)
                            }

                            if let data = thumbData, let img = UIImage(data: data), isCleared {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 58, height: 58)
                                    .clipShape(Circle())
                                    .overlay(Circle().strokeBorder(UnstuffTheme.sage, lineWidth: 3))
                                    .overlay(alignment: .bottomTrailing) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption)
                                            .foregroundStyle(UnstuffTheme.sage)
                                            .background(Circle().fill(.white))
                                    }
                            } else {
                                Circle()
                                    .fill(nodeFill(isToday: isToday, isCleared: isCleared, isSkipped: isSkipped))
                                    .frame(width: isToday ? 60 : 52, height: isToday ? 60 : 52)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(
                                                isToday ? UnstuffTheme.coral : UnstuffTheme.cardBorder(for: colorScheme),
                                                lineWidth: isToday ? 2.5 : 1
                                            )
                                    )
                                    .shadow(
                                        color: isToday ? UnstuffTheme.coral.opacity(0.28) : .clear,
                                        radius: 8,
                                        y: 4
                                    )

                                if isCleared && !isSkipped {
                                    Image(systemName: "checkmark")
                                        .font(.headline.weight(.black))
                                        .foregroundStyle(.white)
                                } else if isSkipped {
                                    Image(systemName: "receipt")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(UnstuffTheme.coral)
                                } else if isToday {
                                    Image(systemName: "sparkles")
                                        .font(.title3.weight(.bold))
                                        .foregroundStyle(.white)
                                } else {
                                    Text("\(day)")
                                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                }
                            }
                        }

                        // Compact caption beneath node: Today, actual logged activity, or clean Day N
                        Text(nodeCaption(day: day, isToday: isToday, isCleared: isCleared, isSkipped: isSkipped, dayItems: dayItems))
                            .font(.system(size: 11, weight: isToday ? .heavy : .semibold, design: .rounded))
                            .foregroundStyle(isToday ? UnstuffTheme.coral : UnstuffTheme.mutedInk(for: colorScheme))
                            .lineLimit(1)
                            .frame(maxWidth: 132)
                    }
                }
                .buttonStyle(.plain)

                // Mini Kip cheering right beside Today's node when winding left
                if isToday && xOffset < 0 {
                    KipMascotView(shell: currentShell, mood: isCleared ? .zen : .eager, size: 54, interactive: false)
                }
            }
            .offset(x: xOffset)

            Spacer(minLength: 0)
        }
    }

    private func nodeCaption(
        day: Int,
        isToday: Bool,
        isCleared: Bool,
        isSkipped: Bool,
        dayItems: [DeclutteredItem]
    ) -> String {
        if isToday {
            return "Day \(day) · Today"
        }
        if isSkipped {
            return "Day \(day) · Tax Paid"
        }
        if let firstCaption = dayItems.first?.caption, !firstCaption.isEmpty {
            return firstCaption
        }
        return isCleared ? "Day \(day) · Cleared" : "Day \(day)"
    }

    private func nodeFill(isToday: Bool, isCleared: Bool, isSkipped: Bool) -> Color {
        if isCleared && !isSkipped {
            return UnstuffTheme.sage
        }
        if isSkipped {
            return UnstuffTheme.coralSoft
        }
        if isToday {
            return UnstuffTheme.coral
        }
        return UnstuffTheme.cardSurface(for: colorScheme)
    }

    // MARK: - Shell Upgrade Milestone Card on the Path

    private func shellMilestoneCard(shell: KipShellStage, unlocked: Bool) -> some View {
        let proLocked = ChallengeRules.requiresPro(forShell: shell, isPro: isPro)
        let effectivelyUnlocked = unlocked && !proLocked

        return Button {
            if proLocked {
                HapticsAndAudio.shared.playTap()
                onRequestPro?()
            } else if effectivelyUnlocked {
                HapticsAndAudio.shared.playKipBoop()
            }
        } label: {
            SolidContentCard(cornerRadius: 20, padding: 14) {
                HStack(spacing: 14) {
                    KipMascotView(
                        shell: shell,
                        mood: effectivelyUnlocked ? .zen : .eager,
                        size: 62,
                        interactive: false
                    )
                    .opacity(effectivelyUnlocked ? 1.0 : 0.55)
                    .saturation(effectivelyUnlocked ? 1.0 : 0.35)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(proLocked ? "PRO SHELL · 7-DAY FREE TRIAL" : (effectivelyUnlocked ? "SHELL UNLOCKED!" : "MILESTONE REWARD"))
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .foregroundStyle(proLocked ? UnstuffTheme.coral : (effectivelyUnlocked ? UnstuffTheme.sage : UnstuffTheme.gold))
                        Text(shell.title)
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                        Text(shell.tagline)
                            .font(.caption)
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                            .lineLimit(2)
                    }
                    Spacer()
                    Image(systemName: proLocked ? "lock.fill" : (effectivelyUnlocked ? "checkmark.seal.fill" : "sparkles"))
                        .font(.title3)
                        .foregroundStyle(proLocked ? UnstuffTheme.coral : (effectivelyUnlocked ? UnstuffTheme.sage : UnstuffTheme.gold))
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Past Day Memory Sheet

    private func dayMemorySheet(forDay day: Int) -> some View {
        let dayItems = itemsByDay[day] ?? []
        let totalQty = dayItems.reduce(0) { $0 + $1.quantity }
        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(skippedDays.contains(day) ? "Day \(day) · Streak Protected" : "Day \(day) · \(totalQty) \(totalQty == 1 ? "Win" : "Items") Logged")
                        .font(.system(.title3, design: .rounded, weight: .bold))

                    if dayItems.isEmpty {
                        SolidContentCard {
                            Text(skippedDays.contains(day) ? "Streak protected via Clutter Tax on Day \(day)." : "Day \(day) cleared!")
                                .font(.subheadline)
                        }
                    } else {
                        ForEach(dayItems) { item in
                            SolidContentCard(cornerRadius: 18, padding: 12) {
                                HStack(spacing: 12) {
                                    if let data = item.thumbnailData, let img = UIImage(data: data) {
                                        Image(uiImage: img)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 60, height: 60)
                                            .clipShape(RoundedRectangle(cornerRadius: 12))
                                    }
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("\(item.category.displayName) ×\(item.quantity)")
                                            .font(.subheadline.weight(.bold))
                                        if !item.caption.isEmpty {
                                            Text("“\(item.caption)”")
                                                .font(.caption)
                                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                        }
                                    }
                                    Spacer()
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
            .navigationTitle("Day \(day) Memory")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
