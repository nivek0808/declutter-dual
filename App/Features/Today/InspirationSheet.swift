import SwiftUI
import UIKit
import UnstuffCore

/// Optional "Can't Decide? Get Inspiration" helper sheet.
/// Keeps Today clean and freeform by default while offering two instant spark options:
/// 1) Roll a curated 2-minute physical declutter idea
/// 2) Scan a messy spot with on-device AI Room Coach (1 free/week, unlimited Pro)
struct InspirationSheet: View {
    let dayNumber: Int
    let isPro: Bool
    let onPickIdea: (DailyMission) -> Void
    let onPickScannedTask: (RoomScanTask, UIImage?) -> Void
    let onRequestUpgrade: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var ideaOffset = 0
    @State private var showRoomScan = false

    private var currentIdea: DailyMission {
        MissionLibrary.mission(forDay: dayNumber, swapOffset: ideaOffset)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        // Section 1: Quick 2-Minute Idea Roller
                        SolidContentCard(cornerRadius: 24, padding: 18) {
                            VStack(alignment: .leading, spacing: 14) {
                                HStack {
                                    Label("QUICK 2-MINUTE IDEA", systemImage: "sparkles")
                                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                                        .foregroundStyle(UnstuffTheme.coral)
                                    Spacer()
                                    Text("~\(currentIdea.estimatedMinutes) min")
                                        .font(.caption2.weight(.heavy))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(UnstuffTheme.sage.opacity(0.14), in: Capsule())
                                        .foregroundStyle(UnstuffTheme.sage)
                                }

                                HStack(alignment: .top, spacing: 14) {
                                    ZStack {
                                        Circle()
                                            .fill(UnstuffTheme.coralSoft)
                                            .frame(width: 52, height: 52)
                                        Image(systemName: currentIdea.symbolName)
                                            .font(.title3.weight(.bold))
                                            .foregroundStyle(UnstuffTheme.coral)
                                    }

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(currentIdea.title)
                                            .font(.system(.headline, design: .rounded, weight: .bold))
                                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                        Text(currentIdea.actionPrompt)
                                            .font(.subheadline)
                                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .id(currentIdea.dayNumber)
                                .transition(.opacity.combined(with: .scale(scale: 0.97)))

                                HStack(spacing: 10) {
                                    Button {
                                        HapticsAndAudio.shared.playTap()
                                        withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                                            ideaOffset += 1
                                        }
                                    } label: {
                                        Label("Roll Another", systemImage: "dice.fill")
                                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 13)
                                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                    }
                                    .glassEffect(.regular.interactive(), in: Capsule())

                                    Button {
                                        HapticsAndAudio.shared.playKipBoop()
                                        onPickIdea(currentIdea)
                                        dismiss()
                                    } label: {
                                        Text("Use This Idea")
                                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 13)
                                            .foregroundStyle(.white)
                                    }
                                    .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                                }
                            }
                        }

                        // Section 2: On-Device AI Room Scan
                        SolidContentCard(cornerRadius: 24, padding: 18) {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Label("AI ROOM COACH", systemImage: "camera.viewfinder")
                                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                                        .foregroundStyle(UnstuffTheme.coral)
                                    Spacer()
                                    Text(isPro ? "UNLIMITED · PRO" : (RoomScannerService.shared.canScan(isPro: false) ? "1 FREE / WEEK" : "PRO"))
                                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(UnstuffTheme.coral.opacity(0.14), in: Capsule())
                                        .foregroundStyle(UnstuffTheme.coral)
                                }

                                Text("Scan a Messy Spot")
                                    .font(.system(.headline, design: .rounded, weight: .bold))
                                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))

                                Text("Point your camera at a messy desk, counter, or closet. On-device AI picks 3 tiny 2-minute tasks so you can start effortlessly.")
                                    .font(.footnote)
                                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                    .fixedSize(horizontal: false, vertical: true)

                                Button {
                                    HapticsAndAudio.shared.playTap()
                                    showRoomScan = true
                                } label: {
                                    Label("Open AI Room Scanner", systemImage: "camera.viewfinder")
                                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .foregroundStyle(.white)
                                }
                                .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                            }
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Need Inspiration?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        HapticsAndAudio.shared.playTap()
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showRoomScan) {
                RoomScanSheet(
                    isPro: isPro,
                    onSelectTask: { task, beforeImg in
                        onPickScannedTask(task, beforeImg)
                        dismiss()
                    },
                    onRequestUpgrade: {
                        dismiss()
                        onRequestUpgrade()
                    }
                )
            }
        }
    }
}
