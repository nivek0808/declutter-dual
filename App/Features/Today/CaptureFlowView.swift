import PhotosUI
import SwiftUI
import UIKit
import UnstuffCore

/// Photo-first 10-second declutter logging flow:
/// Snap 1 quick proof photo -> optionally edit 1-line "What did you clear?" -> Swipe up (or tap) to dissolve with 120Hz particles!
/// On-device AI tags quietly in the background; optional details stay collapsed unless tapped.
struct CaptureFlowView: View {
    let dayNumber: Int
    let mode: ChallengeMode
    let remainingToday: Int
    let activeIdea: DailyMission?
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
    @State private var userEditedCaption = false
    @State private var isTagging = false
    @State private var showOptionalDetails = false
    @State private var dragLook: CGSize = .zero
    @State private var dissolveTriggerPulse = 0
    @FocusState private var isCaptionFocused: Bool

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
            .navigationTitle(hasReadyCard ? "Describe & Dissolve" : "Log Today's Win")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        HapticsAndAudio.shared.playTap()
                        dismiss()
                    }
                }
                if isCaptionFocused {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") {
                            isCaptionFocused = false
                        }
                        .font(.subheadline.weight(.bold))
                    }
                }
            }
            .onAppear {
                if let idea = activeIdea {
                    category = idea.suggestedCategory
                    caption = idea.title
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

    // MARK: - Step 1: Photo-First Proof Picker

    private var chooseSourceView: some View {
        VStack(spacing: 20) {
            KipMascotView(shell: .movingBox, mood: .eager, size: 156, onTap: {
                HapticsAndAudio.shared.playKipBoop()
            })
            .padding(.top, 8)

            if let idea = activeIdea {
                KipSpeechBubble(text: "Done with “\(idea.title)”? Snap your quick proof photo!")
            } else {
                KipSpeechBubble(text: "Snap a quick photo of what you cleared or are letting go of!")
            }

            VStack(spacing: 14) {
                Button {
                    HapticsAndAudio.shared.playTap()
                    showCamera = true
                } label: {
                    Label(beforeImage != nil ? "Snap Clean After Photo" : "Snap Proof Photo", systemImage: "camera.fill")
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

    // MARK: - Step 2: Editable Description + 120Hz Dissolve Card

    private var quickDissolveView: some View {
        ScrollView {
            VStack(spacing: 16) {
                DissolveCardView(
                    externalTriggerPulse: dissolveTriggerPulse,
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
                                        .frame(height: 210)
                                        .frame(maxWidth: .infinity)
                                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                }
                            }

                            HStack(spacing: 8) {
                                Image(systemName: "pencil")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(UnstuffTheme.coral)
                                TextField(
                                    isTagging ? "Kip is spotting what you cleared..." : "What did you clear? (e.g., Old cords)",
                                    text: $caption
                                )
                                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                .focused($isCaptionFocused)
                                .submitLabel(.done)
                                .onSubmit { isCaptionFocused = false }
                                .onChange(of: caption) { _, newValue in
                                    if !isTagging && !newValue.isEmpty {
                                        userEditedCaption = true
                                    }
                                }

                                if mode != .microZones {
                                    Text("×\(quantity)")
                                        .font(.caption.weight(.heavy))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(UnstuffTheme.coral.opacity(0.14), in: Capsule())
                                        .foregroundStyle(UnstuffTheme.coral)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(UnstuffTheme.canvas(for: colorScheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                            Label("Swipe card upward to dissolve", systemImage: "arrow.up.circle.fill")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(UnstuffTheme.coral)
                        }
                    }
                }
                .frame(height: 334)

                // Fast 1-tap Full Pile toggle for Daily 5 mode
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

                // Accessible tap-to-dissolve button — triggers the EXACT same 120Hz particle burst!
                Button {
                    isCaptionFocused = false
                    dissolveTriggerPulse += 1
                } label: {
                    Text(mode == .microZones ? "Dissolve & Log Today's Win" : "Dissolve (\(quantity) \(quantity == 1 ? "Item" : "Items"))")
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
                            Text("Add category or $ earned (optional)")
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
        .scrollDismissesKeyboard(.interactively)
    }

    private func beforeAfterPreview(before: UIImage, after: UIImage) -> some View {
        ZStack {
            HStack(spacing: 8) {
                ZStack(alignment: .bottomLeading) {
                    Image(uiImage: before)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 210)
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
                        .frame(height: 210)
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
            if !userEditedCaption && activeIdea == nil {
                caption = result.caption
            }
            isTagging = false
        }
    }

    private func commitAndDismiss() {
        let dollars = Double(lootDollarText.replacingOccurrences(of: ",", with: ".")) ?? 0
        let lootCents = fate == .sold ? max(0, Int((dollars * 100).rounded())) : 0
        let thumbData = capturedImage.flatMap { PhotoProcessor.processForLocalArchive($0) }
        let trimmed = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalCaption = trimmed.isEmpty ? (activeIdea?.title ?? "Cleared clutter!") : trimmed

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
