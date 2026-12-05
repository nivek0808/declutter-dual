import PhotosUI
import SwiftUI
import UIKit
import UnstuffCore

/// "Where Do I Start?" On-Device AI Room Scan sheet.
/// Breaks clutter overwhelm by analyzing a quick photo of a messy spot and surfacing 3 tiny 2-minute tasks.
struct RoomScanSheet: View {
    let isPro: Bool
    let onSelectTask: (RoomScanTask, UIImage?) -> Void
    let onRequestUpgrade: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var showCamera = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var scannedImage: UIImage?
    @State private var isAnalyzing = false
    @State private var result: RoomScanResult?

    private var canScanNow: Bool {
        RoomScannerService.shared.canScan(isPro: isPro)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        if isAnalyzing {
                            analyzingView
                        } else if let result {
                            resultsView(result)
                        } else {
                            introView
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Where Do I Start?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        HapticsAndAudio.shared.playTap()
                        dismiss()
                    }
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPickerView(sourceType: .camera) { img in
                    runAnalysis(on: img)
                }
                .ignoresSafeArea()
            }
            .onChange(of: selectedPhotoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        runAnalysis(on: image)
                    }
                }
            }
        }
    }

    private var introView: some View {
        VStack(spacing: 20) {
            KipMascotView(shell: .movingBox, mood: .eager, size: 164, onTap: {
                HapticsAndAudio.shared.playKipBoop()
            })
            .padding(.top, 6)

            VStack(spacing: 8) {
                Text("Feeling stuck looking at a mess?")
                    .font(.system(.title2, design: .rounded, weight: .heavy))
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    .multilineTextAlignment(.center)

                Text("Snap a quick photo of any messy desk, counter, or closet. On-device AI picks 3 effortless 2-minute tasks so you don't have to think.")
                    .font(.subheadline)
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    .multilineTextAlignment(.center)
            }

            // Free allowance / Pro badge
            HStack(spacing: 6) {
                Image(systemName: isPro ? "sparkles" : (canScanNow ? "gift.fill" : "lock.fill"))
                    .font(.caption.weight(.bold))
                Text(isPro
                     ? "Unlimited AI Room Scans · Pro Active"
                     : (canScanNow
                        ? "1 Free AI Room Scan available this week"
                        : "Weekly free scan used · Next free scan in \(RoomScannerService.shared.daysUntilNextFreeScan())d"))
                    .font(.caption.weight(.bold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background((canScanNow ? UnstuffTheme.sage : UnstuffTheme.coral).opacity(0.14), in: Capsule())
            .foregroundStyle(canScanNow ? UnstuffTheme.sage : UnstuffTheme.coral)

            if canScanNow {
                VStack(spacing: 12) {
                    Button {
                        HapticsAndAudio.shared.playTap()
                        showCamera = true
                    } label: {
                        Label("Scan a Messy Spot", systemImage: "camera.viewfinder")
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .foregroundStyle(.white)
                    }
                    .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label("Choose Photo From Library", systemImage: "photo.on.rectangle")
                            .font(.system(.headline, design: .rounded, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                    }
                    .glassEffect(.regular.interactive(), in: Capsule())
                }
            } else {
                SolidContentCard(cornerRadius: 22, padding: 18) {
                    VStack(spacing: 12) {
                        Text("Unlock Unlimited AI Room Scans")
                            .font(.system(.headline, design: .rounded, weight: .bold))
                        Text("Start your 7-day free trial of Unstuff Pro for unlimited room coaching, App Lock, and Kip's Liquid Glass shell.")
                            .font(.footnote)
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                            .multilineTextAlignment(.center)
                        Button {
                            HapticsAndAudio.shared.playTap()
                            dismiss()
                            onRequestUpgrade()
                        } label: {
                            Text("Start 7-Day Free Trial")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .foregroundStyle(.white)
                        }
                        .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
                    }
                }
            }

            Label("100% on-device — your room photos never leave your iPhone.", systemImage: "lock.shield")
                .font(.caption)
                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                .padding(.top, 4)
        }
    }

    private var analyzingView: some View {
        VStack(spacing: 20) {
            if let img = scannedImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 190)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(.black.opacity(0.25))
                    )
                    .overlay {
                        ProgressView()
                            .controlSize(.large)
                            .tint(.white)
                    }
            }

            KipMascotView(shell: .movingBox, mood: .eager, size: 136, interactive: false)
            KipSpeechBubble(text: "Spotting the 3 easiest 2-minute wins in your space...")
        }
        .padding(.top, 16)
    }

    private func resultsView(_ scan: RoomScanResult) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if let img = scannedImage {
                HStack(spacing: 14) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 72, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        Text("KIP'S 3 EASY STARTERS")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(UnstuffTheme.coral)
                        Text(scan.detectedArea)
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                        Text("Pick just ONE to clear right now — ignore the rest.")
                            .font(.caption)
                            .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    }
                    Spacer(minLength: 0)
                }
            }

            VStack(spacing: 12) {
                ForEach(Array(scan.tasks.enumerated()), id: \.element.id) { idx, task in
                    Button {
                        HapticsAndAudio.shared.playTap()
                        onSelectTask(task, scannedImage)
                        dismiss()
                    } label: {
                        SolidContentCard(cornerRadius: 20, padding: 15) {
                            HStack(alignment: .top, spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(UnstuffTheme.coral.opacity(0.14))
                                        .frame(width: 40, height: 40)
                                    Text("\(idx + 1)")
                                        .font(.system(.headline, design: .rounded, weight: .heavy))
                                        .foregroundStyle(UnstuffTheme.coral)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(task.title)
                                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                                            .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                        Spacer()
                                        Text("~\(task.estimatedMinutes) min")
                                            .font(.caption2.weight(.heavy))
                                            .foregroundStyle(UnstuffTheme.sage)
                                    }
                                    Text(task.action)
                                        .font(.footnote)
                                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)

                                    Label("Set as Today's Spot", systemImage: "checkmark.circle.fill")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(UnstuffTheme.coral)
                                        .padding(.top, 2)
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            if canScanNow {
                Button("Scan a Different Spot") {
                    HapticsAndAudio.shared.playTap()
                    result = nil
                    scannedImage = nil
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
            }
        }
    }

    private func runAnalysis(on image: UIImage) {
        scannedImage = image
        isAnalyzing = true
        RoomScannerService.shared.recordScanUsed(isPro: isPro)
        Task {
            let scanResult = await RoomScannerService.shared.analyze(image: image)
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                isAnalyzing = false
                result = scanResult
            }
            HapticsAndAudio.shared.playSuccessChime()
        }
    }
}
