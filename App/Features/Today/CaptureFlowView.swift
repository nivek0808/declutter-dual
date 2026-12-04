import PhotosUI
import SwiftUI
import UIKit
import UnstuffCore

struct CaptureFlowView: View {
    let dayNumber: Int
    let remainingToday: Int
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
    @State private var isDigitalMode = false
    @State private var digitalNote = "Deleted blurry photos & unused apps"

    @State private var category: ItemCategory = .decor
    @State private var fate: ItemFate = .donated
    @State private var quantity: Int = 1
    @State private var lootDollarText: String = ""
    @State private var caption: String = "Ready to let go"
    @State private var isTagging = false
    @State private var dragLook: CGSize = .zero

    private var hasReadyCard: Bool {
        capturedImage != nil || isDigitalMode
    }

    var body: some View {
        NavigationStack {
            ZStack {
                UnstuffTheme.canvas(for: colorScheme).ignoresSafeArea()

                if !hasReadyCard {
                    chooseSourceView
                } else {
                    reviewAndDissolveView
                }
            }
            .navigationTitle(hasReadyCard ? "Swipe Up to Unstuff" : "Log Clutter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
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

    // MARK: - Source Picker (Camera, Library, or Digital Quick-Log)

    private var chooseSourceView: some View {
        VStack(spacing: 22) {
            KipMascotView(shell: .movingBox, mood: .eager, size: 150)
                .padding(.top, 12)

            VStack(spacing: 6) {
                Text("Day \(dayNumber) · \(remainingToday) left")
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                Text("Snap what you're letting go of — or clear digital junk for a fast win.")
                    .font(.subheadline)
                    .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 16)

            VStack(spacing: 14) {
                Button {
                    HapticsAndAudio.shared.playTap()
                    showCamera = true
                } label: {
                    Label("Snap Photo Proof", systemImage: "camera.fill")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 17)
                        .foregroundStyle(.white)
                }
                .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())

                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    Label("Choose From Photo Library", systemImage: "photo.on.rectangle")
                        .font(.system(.headline, design: .rounded, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                }
                .glassEffect(.regular.interactive(), in: Capsule())

                Button {
                    HapticsAndAudio.shared.playTap()
                    isDigitalMode = true
                    category = .digital
                    fate = .trashed
                    Task {
                        isTagging = true
                        let tagged = await ItemTagger.shared.tagDigital(note: digitalNote)
                        caption = tagged.caption
                        isTagging = false
                    }
                } label: {
                    Label("Quick Digital Declutter (Photos / Apps)", systemImage: "iphone.gen3.slash")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .foregroundStyle(UnstuffTheme.coral)
                }
                .glassEffect(.regular.interactive(), in: Capsule())
            }
            .padding(.horizontal, 22)

            Spacer()
        }
    }

    // MARK: - Review & Swipe-to-Dissolve Stage

    private var reviewAndDissolveView: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Swipe-to-dissolve hero card
                DissolveCardView(
                    onDragChanged: { dragLook = $0 },
                    onDissolveCompleted: {
                        commitAndDismiss()
                    }
                ) {
                    SolidContentCard(cornerRadius: 26, padding: 14) {
                        VStack(spacing: 12) {
                            if let img = capturedImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(height: 205)
                                    .frame(maxWidth: .infinity)
                                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            } else {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(UnstuffTheme.coralSoft)
                                        .frame(height: 160)
                                    VStack(spacing: 8) {
                                        Image(systemName: "iphone.gen3")
                                            .font(.system(size: 40, weight: .semibold))
                                            .foregroundStyle(UnstuffTheme.coral)
                                        TextField("What digital clutter did you clear?", text: $digitalNote)
                                            .font(.subheadline.weight(.medium))
                                            .multilineTextAlignment(.center)
                                            .padding(.horizontal, 16)
                                    }
                                }
                            }

                            HStack {
                                if isTagging {
                                    ProgressView().scaleEffect(0.8)
                                    Text("Kip is inspecting...")
                                        .font(.footnote)
                                        .foregroundStyle(UnstuffTheme.mutedInk(for: colorScheme))
                                } else {
                                    Text("“\(caption)”")
                                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                        .foregroundStyle(UnstuffTheme.ink(for: colorScheme))
                                        .lineLimit(1)
                                }
                                Spacer()
                                Label("×\(quantity)", systemImage: "square.stack.fill")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(UnstuffTheme.coral.opacity(0.14), in: Capsule())
                                    .foregroundStyle(UnstuffTheme.coral)
                            }

                            Label("Swipe card upward to dissolve", systemImage: "arrow.up.circle.fill")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(UnstuffTheme.coral)
                        }
                    }
                }
                .frame(height: capturedImage != nil ? 305 : 260)

                // Batch quantity stepper (solves the Day 25 Wall!)
                SolidContentCard(cornerRadius: 20, padding: 14) {
                    VStack(spacing: 12) {
                        Stepper(value: $quantity, in: 1...ChallengeRules.maxBatchQuantity) {
                            HStack {
                                Text("Item Count")
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text("\(quantity) \(quantity == 1 ? "item" : "items")")
                                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                                    .foregroundStyle(UnstuffTheme.coral)
                            }
                        }

                        Divider()

                        // Category horizontal pills
                        VStack(alignment: .leading, spacing: 8) {
                            Text("CATEGORY")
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
                                                .background(
                                                    Capsule()
                                                        .fill(selected ? UnstuffTheme.coral : UnstuffTheme.canvas(for: colorScheme))
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }

                        Divider()

                        // Fate pills + optional Sold Loot $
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
                                                .background(
                                                    Capsule()
                                                        .fill(selected ? UnstuffTheme.sage : UnstuffTheme.canvas(for: colorScheme))
                                                )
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
                }

                // Accessible tap button fallback for users who prefer tap over swipe
                Button {
                    HapticsAndAudio.shared.playDissolveBurst()
                    commitAndDismiss()
                } label: {
                    Text("Let Go (\(quantity) \(quantity == 1 ? "Item" : "Items"))")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .foregroundStyle(.white)
                }
                .glassEffect(.regular.tint(UnstuffTheme.coral).interactive(), in: Capsule())
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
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
        let finalCaption = isDigitalMode ? digitalNote : caption

        onItemDissolved(
            quantity,
            category,
            fate,
            lootCents,
            finalCaption,
            isDigitalMode,
            thumbData
        )
        dismiss()
    }
}
