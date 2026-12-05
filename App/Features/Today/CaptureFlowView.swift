import PhotosUI
import SwiftUI
import UIKit
import UnstuffCore

/// Zero-homework 10-second physical capture flow:
/// Snap 1 proof photo (or pick from Photos) -> Immediately swipe up to dissolve!
/// On-device AI tags quietly in the background; optional details stay collapsed unless tapped.
struct CaptureFlowView: View {
    let dayNumber: Int
    let mode: ChallengeMode
    let remainingToday: Int
    let mission: DailyMission?
    var beforeImage: UIImage? = nil
    let onItemDissolved: (
        _ quantity: Int,
        _ category: ItemCategory,
        _ fate: ItemFate,
        _ lootCents: Int,
        _ caption: String,
        _ isDigital: Bool,
        _ thumbnailData: Data?
    ) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var capturedImage: UIImage?
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showCamera = false

    @State private var category: ItemCategory = .decor
    @State private var fate: ItemFate = .donated
    @State private var quantity: Int = 1
    @State private var lootDollarText: String = ""
    @State private var caption: String = ""
    @State private var isTagging = false
    @State private var showOptionalDetails = false
    @State private var dragLook: CGSize = .zero

    private var hasReadyCard: Bool {
        capturedImage != nil
    }

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                if !hasReadyCard {
                    chooseSourceView
                } else {
                    quickDissolveView
                }
            }
            .navigationTitle(hasReadyCard ? "Swipe Up to Dissolve" : "Snap Your After Photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        HapticsAndAudio.shared.playTap()
                        dismiss()
                    }
                }
            }
            .onAppear {
                if let m = mission {
                    category = m.suggestedCategory
                    caption = m.title
                }
                if mode == .dailyFive && remainingToday >= 5 {
                    quantity = 5
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPickerView(sourceType: .camera) { img in
                    handleNewImage(img)
                }
                .ignoresSafeArea()
            }
            .onChange(of: selectedPhotoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        handleNewImage(image)
                    }
                }
            }
        }
    }

    // MARK: - Step 1: 1-Tap Physical Proof Picker

    private var chooseSourceView: some View {
        VStack(spacing: 20) {
            KipMascotView(shell: .movingBox, mood: .eager, size: 156, onTap: {
                HapticsAndAudio.shared.playKipBoop()
            })
            .padding(.top, 8)

            if let m = mission {
                KipSpeechBubble(text: "All done with “\(m.title)”? Snap a quick after photo!")
            } else {
                KipSpeechBubble(text: "Snap 1 quick proof photo of the pile or clean spot!")
            }

            VStack(spacing: 14) {
                Button {
                    HapticsAndAudio.shared.playTap()
                    showCamera = true
                } label: {
                    Label(beforeImage != nil ? "Snap Clean After Photo" : "Snap Quick Proof Photo", systemImage: "camera.fill")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 17)
                        .foregroundStyle(.white)
                }
                .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())

                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    Label("Pick From Photo Library", systemImage: "photo.on.rectangle")
                        .font(.system(.headline, design: .rounded, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                }
                .glassEffect(.regular.interactive(), in: Capsule())
            }
            .padding(.horizontal, 22)

            Spacer()
        }
    }

    // MARK: - Step 2: Instant Swipe-to-Dissolve (with Before -> After split when scanned!)

    private var quickDissolveView: some View {
        ScrollView {
            VStack(spacing: 16) {
                DissolveCardView(
                    onDragChanged: { dragLook = $0 },
                    onDissolveCompleted: {
                        commitAndDismiss()
                    }
                ) {
                    SolidContentCard(cornerRadius: 26, padding: 14) {
                        VStack(spacing: 12) {
                            if let afterImg = capturedImage {
                                if let beforeImg = beforeImage {
                                    beforeAfterPreview(before: beforeImg, after: afterImg)
                                } else {
                                    Image(uiImage: afterImg)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(height: 215)
                                        .frame(maxWidth: .infinity)
                                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                }
                            }

                            HStack {
                                if isTagging {
                                    ProgressView().scaleEffect(0.8)
                                    Text("Kip is admiring your work...")
                                        .font(.footnote)
                                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                } else {
                                    Text(caption.isEmpty ? "Ready to dissolve!" : "“\(caption)”")
                                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                        .lineLimit(1)
                                }
                                Spacer()
                                if mode != .microZones {
                                    Text("×\(quantity)")
                                        .font(.caption.weight(.heavy))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(UnstuffTheme.coral.opacity(0.14), in: Capsule())
                                        .foregroundStyle(UnstuffTheme.coral)
                                }
                            }

                            Label("Swipe card upward to dissolve", systemImage: "arrow.up.circle.fill")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(UnstuffTheme.coral)
                        }
                    }
                }
                .frame(height: 316)

                // Fast 1-tap Full Pile toggle for Daily 5 mode (so 1 group photo clears the whole day!)
                if mode == .dailyFive {
                    HStack(spacing: 10) {
                        Button {
                            HapticsAndAudio.shared.playTap()
                            quantity = 1
                        } label: {
                            Text("1 Item")
                                .font(.footnote.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .foregroundStyle(quantity == 1 ? .white : UnstuffTheme.ink(for: colorScheme))
                                .background(Capsule().fill(quantity == 1 ? UnstuffTheme.coral : UnstuffTheme.cardSurface(for: colorScheme)))
                        }
                        .buttonStyle(.plain)

                        Button {
                            HapticsAndAudio.shared.playTap()
                            quantity = 5
                        } label: {
                            Text("Full Pile of 5 (Done Today!)")
                                .font(.footnote.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .foregroundStyle(quantity == 5 ? .white : UnstuffTheme.ink(for: colorScheme))
                                .background(Capsule().fill(quantity == 5 ? UnstuffTheme.sage : UnstuffTheme.cardSurface(for: colorScheme)))
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Accessible tap-to-dissolve button (always available without opening optional details)
                Button {
                    HapticsAndAudio.shared.playDissolveBurst()
                    commitAndDismiss()
                } label: {
                    Text(mode == .microZones ? "Complete Today's Mission" : "Dissolve (\(quantity) \(quantity == 1 ? "Item" : "Items"))")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .foregroundStyle(.white)
                }
                .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())

                // Optional Details Drawer — collapsed by default so ZERO categorizing homework!
                SolidContentCard(cornerRadius: 20, padding: 14) {
                    DisclosureGroup(isExpanded: $showOptionalDetails) {
                        VStack(spacing: 12) {
                            if mode != .microZones {
                                Stepper(value: $quantity, in: 1...ChallengeRules.maxBatchQuantity) {
                                    HStack {
                                        Text("Item Count")
                                            .font(.subheadline.weight(.semibold))
                                        Spacer()
                                        Text("\(quantity)")
                                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                                            .foregroundStyle(UnstuffTheme.coral)
                                    }
                                }
                                Divider()
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("CATEGORY (AUTO-TAGGED)")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(ItemCategory.allCases) { cat in
                                            let selected = category == cat
                                            Button {
                                                HapticsAndAudio.shared.playTap()
                                                category = cat
                                            } label: {
                                                Label(cat.displayName, systemImage: cat.symbolName)
                                                    .font(.caption.weight(.semibold))
                                                    .padding(.horizontal, 12)
                                                    .padding(.vertical, 8)
                                                    .foregroundStyle(selected ? .white : UnstuffTheme.ink(for: colorScheme))
                                                    .background(Capsule().fill(selected ? UnstuffTheme.coral : UnstuffTheme.canvas(for: colorScheme)))
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }

                            Divider()

                            VStack(alignment: .leading, spacing: 8) {
                                Text("WHAT HAPPENED TO IT?")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(ItemFate.allCases) { f in
                                            let selected = fate == f
                                            Button {
                                                HapticsAndAudio.shared.playTap()
                                                fate = f
                                            } label: {
                                                Label(f.displayName, systemImage: f.symbolName)
                                                    .font(.caption.weight(.semibold))
                                                    .padding(.horizontal, 12)
                                                    .padding(.vertical, 8)
                                                    .foregroundStyle(selected ? .white : UnstuffTheme.ink(for: colorScheme))
                                                    .background(Capsule().fill(selected ? UnstuffTheme.sage : UnstuffTheme.canvas(for: colorScheme)))
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }

                                if fate == .sold {
                                    HStack {
                                        Text("Loot Earned ($)")
                                            .font(.subheadline.weight(.medium))
                                        Spacer()
                                        TextField("0.00", text: $lootDollarText)
                                            .keyboardType(.decimalPad)
                                            .multilineTextAlignment(.trailing)
                                            .font(.system(.body, design: .monospaced, weight: .bold))
                                            .frame(width: 96)
                                            .padding(8)
                                            .background(UnstuffTheme.canvas(for: colorScheme), in: RoundedRectangle(cornerRadius: 10))
                                    }
                                    .padding(.top, 4)
                                }
                            }
                        }
                        .padding(.top, 10)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "tag.fill")
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                            Text("Add details or $ earned (optional)")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                        }
                    }
                    .tint(UnstuffTheme.coral)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }

    private func beforeAfterPreview(before: UIImage, after: UIImage) -> some View {
        ZStack {
            HStack(spacing: 8) {
                ZStack(alignment: .bottomLeading) {
                    Image(uiImage: before)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 215)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    Text("BEFORE")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.black.opacity(0.62), in: Capsule())
                        .foregroundStyle(.white)
                        .padding(8)
                }

                ZStack(alignment: .bottomTrailing) {
                    Image(uiImage: after)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 215)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    Text("AFTER")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(UnstuffTheme.sage, in: Capsule())
                        .foregroundStyle(.white)
                        .padding(8)
                }
            }

            Image(systemName: "arrow.right")
                .font(.caption.weight(.black))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(UnstuffTheme.coral, in: Circle())
                .shadow(color: .black.opacity(0.22), radius: 4, y: 2)
        }
    }

    private func handleNewImage(_ image: UIImage) {
        capturedImage = image
        isTagging = true
        Task {
            let result = await ItemTagger.shared.tag(image: image)
            category = result.category
            caption = result.caption
            isTagging = false
        }
    }

    private func commitAndDismiss() {
        let dollars = Double(lootDollarText.replacingOccurrences(of: ",", with: ".")) ?? 0
        let lootCents = fate == .sold ? max(0, Int((dollars * 100).rounded())) : 0
        let thumbData = capturedImage.flatMap { PhotoProcessor.processForLocalArchive($0) }
        let finalCaption = caption.isEmpty ? (mission?.title ?? "Unstuffed!") : caption

        onItemDissolved(
            quantity,
            category,
            fate,
            lootCents,
            finalCaption,
            false,
            thumbData
        )
        dismiss()
    }
}
