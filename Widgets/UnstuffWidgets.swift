import ActivityKit
import SwiftUI
import UnstuffCore
import WidgetKit

// MARK: - Widget Timeline Provider

struct UnstuffEntry: TimelineEntry {
    let date: Date
    let snapshot: SharedSnapshot
    let kip: KipPresentation
}

struct UnstuffProvider: TimelineProvider {
    func placeholder(in context: Context) -> UnstuffEntry {
        makeEntry(for: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (UnstuffEntry) -> Void) {
        completion(makeEntry(for: Date(), snapshot: SharedSnapshot.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UnstuffEntry>) -> Void) {
        let now = Date()
        let snap = SharedSnapshot.load()
        var entries: [UnstuffEntry] = [makeEntry(for: now, snapshot: snap)]

        // Schedule mood-shift updates at 7:00 PM (Kip side-eye!) and local midnight
        let cal = Calendar.current
        if let sevenPM = cal.date(bySettingHour: 19, minute: 0, second: 0, of: now), sevenPM > now {
            entries.append(makeEntry(for: sevenPM, snapshot: snap))
        }
        let midnight = ChallengeRules.nextMidnight(from: now, calendar: cal)
        entries.append(makeEntry(for: midnight, snapshot: snap))

        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func makeEntry(for date: Date, snapshot: SharedSnapshot) -> UnstuffEntry {
        let hour = Calendar.current.component(.hour, from: date)
        let kip = KipStateEngine.evaluate(
            daysCompleted: snapshot.daysCompleted,
            completedToday: snapshot.completedToday,
            quotaToday: snapshot.quotaToday,
            hourOfDay: hour,
            skippedToday: snapshot.skippedToday
        )
        return UnstuffEntry(date: date, snapshot: snapshot, kip: kip)
    }
}

// MARK: - Compact Vector Kip Badge for Widgets & Dynamic Island

private struct WidgetKipGlyph: View {
    let mood: KipMood
    let shell: KipShellStage
    var size: CGFloat = 46

    private let coral = Color(red: 0.949, green: 0.392, blue: 0.286)
    private let kraft = Color(red: 0.816, green: 0.620, blue: 0.435)

    var body: some View {
        Canvas { ctx, s in
            let w = s.width
            let h = s.height
            let cx = w * 0.5
            let cy = h * 0.56

            // Shell / box backdrop
            let boxRect = CGRect(x: cx - w * 0.36, y: cy - h * 0.14, width: w * 0.72, height: h * 0.46)
            if mood == .guilty {
                ctx.fill(Path(roundedRect: boxRect, cornerRadius: w * 0.10), with: .color(Color(red: 0.16, green: 0.17, blue: 0.20)))
            } else if shell == .liquidGlass {
                ctx.fill(
                    Path(ellipseIn: CGRect(x: cx - w * 0.38, y: cy - h * 0.34, width: w * 0.76, height: h * 0.62)),
                    with: .linearGradient(
                        Gradient(colors: [Color.cyan.opacity(0.55), Color.purple.opacity(0.35), Color.white.opacity(0.8)]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: w, y: h)
                    )
                )
            } else {
                ctx.fill(Path(roundedRect: boxRect, cornerRadius: w * 0.08), with: .color(kraft))
            }

            // Kip coral dome peeking out
            let headRect = CGRect(x: cx - w * 0.26, y: cy - h * 0.24, width: w * 0.52, height: h * 0.36)
            ctx.fill(Path(ellipseIn: headRect), with: .color(coral))

            // Expressive eyes
            let eyeR = w * 0.10
            let eyeY = cy - h * 0.20
            for dx in [-w * 0.12, w * 0.12] {
                let eRect = CGRect(x: cx + dx - eyeR, y: eyeY - eyeR, width: eyeR * 2, height: eyeR * 2)
                ctx.fill(Path(ellipseIn: eRect), with: .color(.white))
                let pR = eyeR * 0.56
                let shift: CGFloat = mood == .suspicious ? eyeR * 0.25 : 0
                let pRect = CGRect(x: cx + dx + shift - pR, y: eyeY - pR, width: pR * 2, height: pR * 2)
                ctx.fill(Path(ellipseIn: pRect), with: .color(.black))
                if mood == .suspicious {
                    let lid = CGRect(x: eRect.minX, y: eRect.minY, width: eRect.width, height: eRect.height * 0.45)
                    ctx.fill(Path(lid), with: .color(coral))
                }
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Home & Lock Screen Widget Views

struct UnstuffWidgetView: View {
    let entry: UnstuffEntry
    @Environment(\.widgetFamily) private var family

    private let coral = Color(red: 0.949, green: 0.392, blue: 0.286)
    private let sage = Color(red: 0.290, green: 0.616, blue: 0.435)

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: entry.snapshot.progress) {
                Text("Kip")
            } currentValueLabel: {
                Text("\(entry.snapshot.completedToday)/\(entry.snapshot.quotaToday)")
                    .font(.system(.caption2, design: .rounded, weight: .bold))
            }
            .gaugeStyle(.accessoryCircular)
            .widgetURL(URL(string: "unstuff://capture"))

        case .accessoryRectangular:
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Unstuff · Day \(entry.snapshot.dayNumber)")
                        .font(.caption.weight(.bold))
                    Text(entry.snapshot.isQuotaMet ? "Quota cleared!" : "\(entry.snapshot.remainingToday) left today")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    ProgressView(value: entry.snapshot.progress)
                }
            }
            .widgetURL(URL(string: "unstuff://capture"))

        case .systemMedium:
            HStack(spacing: 14) {
                WidgetKipGlyph(mood: entry.kip.mood, shell: entry.kip.shell, size: 74)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("DAY \(entry.snapshot.dayNumber)")
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(coral)
                        Spacer()
                        Label("\(entry.snapshot.streakCount)", systemImage: "flame.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(coral)
                    }
                    Text(entry.snapshot.isQuotaMet ? "All clear today!" : "\(entry.snapshot.remainingToday) more to unstuff")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                    Text(entry.kip.quip)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    ProgressView(value: entry.snapshot.progress)
                        .tint(entry.snapshot.isQuotaMet ? sage : coral)
                }
            }
            .padding(4)
            .widgetURL(URL(string: "unstuff://capture"))

        default: // .systemSmall
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    WidgetKipGlyph(mood: entry.kip.mood, shell: entry.kip.shell, size: 42)
                    Spacer()
                    Label("\(entry.snapshot.streakCount)", systemImage: "flame.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(coral)
                }
                Spacer()
                Text("Day \(entry.snapshot.dayNumber)")
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(coral)
                Text("\(entry.snapshot.completedToday) of \(entry.snapshot.quotaToday)")
                    .font(.system(.title3, design: .rounded, weight: .heavy))
                    .monospacedDigit()
                ProgressView(value: entry.snapshot.progress)
                    .tint(entry.snapshot.isQuotaMet ? sage : coral)
            }
            .widgetURL(URL(string: "unstuff://capture"))
        }
    }
}

struct UnstuffHomeWidget: Widget {
    let kind: String = "UnstuffHomeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: UnstuffProvider()) { entry in
            UnstuffWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    Color(red: 0.985, green: 0.968, blue: 0.945)
                }
        }
        .configurationDisplayName("Kip's Daily Unstuff")
        .description("Watch Kip's mood shift as midnight approaches and jump straight to decluttering.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

// MARK: - Live Activity & Dynamic Island

struct UnstuffLiveActivity: Widget {
    private let coral = Color(red: 0.949, green: 0.392, blue: 0.286)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: UnstuffActivityAttributes.self) { context in
            // Lock Screen / Banner Live Activity
            HStack(spacing: 14) {
                WidgetKipGlyph(
                    mood: KipMood(rawValue: context.state.moodRaw) ?? .eager,
                    shell: KipShellStage(rawValue: context.state.shellStageRaw) ?? .movingBox,
                    size: 48
                )

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Day \(context.state.dayNumber) · Unstuff")
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                        Spacer()
                        Text(context.state.midnightTarget, style: .timer)
                            .font(.system(.caption, design: .monospaced, weight: .bold))
                            .foregroundStyle(coral)
                    }
                    Text(
                        context.state.remainingToday == 0
                            ? "Quota cleared! Kip is proud."
                            : "Kip needs \(context.state.remainingToday) more \(context.state.remainingToday == 1 ? "item" : "items") before midnight"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    ProgressView(value: context.state.progress)
                        .tint(coral)
                }
            }
            .padding(14)
            .widgetURL(URL(string: "unstuff://capture"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    WidgetKipGlyph(
                        mood: KipMood(rawValue: context.state.moodRaw) ?? .eager,
                        shell: KipShellStage(rawValue: context.state.shellStageRaw) ?? .movingBox,
                        size: 38
                    )
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(context.state.completedToday)/\(context.state.quotaToday)")
                            .font(.system(.headline, design: .rounded, weight: .heavy))
                            .foregroundStyle(coral)
                        Text(context.state.midnightTarget, style: .timer)
                            .font(.caption2.monospacedDigit())
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        ProgressView(value: context.state.progress)
                            .tint(coral)
                        Text(
                            context.state.remainingToday == 0
                                ? "Today's clutter dissolved!"
                                : "Tap to dissolve \(context.state.remainingToday) remaining"
                        )
                        .font(.caption2.weight(.semibold))
                    }
                }
            } compactLeading: {
                Image(systemName: "sparkles")
                    .foregroundStyle(coral)
            } compactTrailing: {
                Text("\(context.state.completedToday)/\(context.state.quotaToday)")
                    .font(.system(.caption2, design: .rounded, weight: .bold))
                    .foregroundStyle(coral)
            } minimal: {
                Text("\(context.state.remainingToday)")
                    .font(.system(.caption2, design: .rounded, weight: .heavy))
                    .foregroundStyle(coral)
            }
            .widgetURL(URL(string: "unstuff://capture"))
        }
    }
}

@main
struct UnstuffWidgetBundle: WidgetBundle {
    var body: some Widget {
        UnstuffHomeWidget()
        UnstuffLiveActivity()
    }
}
