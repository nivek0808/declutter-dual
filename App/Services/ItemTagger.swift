import Foundation
import UIKit
import UnstuffCore
import Vision
#if canImport(FoundationModels)
import FoundationModels
#endif

struct ItemTagResult: Sendable {
    let category: ItemCategory
    let caption: String
}

/// On-device item classifier using Apple Vision (all iOS 26 devices)
/// enriched by iOS 26 FoundationModels (Apple Intelligence devices) for playful Kip farewells.
actor ItemTagger {
    static let shared = ItemTagger()

    func tag(image: UIImage) async -> ItemTagResult {
        let visionLabels = classifyWithVision(image: image)
        let category = mapLabelsToCategory(visionLabels)
        let primaryLabel = visionLabels.first ?? category.displayName.lowercased()
        let caption = await generateFarewellCaption(label: primaryLabel, category: category)
        return ItemTagResult(category: category, caption: caption)
    }

    func tagDigital(note: String = "digital clutter") async -> ItemTagResult {
        let caption = await generateFarewellCaption(label: note, category: .digital)
        return ItemTagResult(category: .digital, caption: caption)
    }

    private func classifyWithVision(image: UIImage) -> [String] {
        guard let cgImage = image.cgImage else { return [] }
        let request = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
            let observations = request.results ?? []
            return observations
                .filter { $0.confidence >= 0.22 }
                .prefix(6)
                .map { $0.identifier.lowercased().replacingOccurrences(of: "_", with: " ") }
        } catch {
            return []
        }
    }

    private func mapLabelsToCategory(_ labels: [String]) -> ItemCategory {
        let joined = labels.joined(separator: " ")

        if containsAny(joined, ["shirt", "jeans", "jacket", "shoe", "sneaker", "sock", "coat", "dress", "sweater", "hat", "clothing", "apparel", "textile", "fabric", "bag", "handbag"]) {
            return .clothes
        }
        if containsAny(joined, ["mug", "cup", "plate", "bowl", "pan", "pot", "utensil", "kitchen", "bottle", "jar", "blender", "tupperware", "food", "cutlery", "coffee"]) {
            return .kitchen
        }
        if containsAny(joined, ["paper", "document", "receipt", "envelope", "mail", "notebook", "folder", "cardboard", "letter", "stationery"]) {
            return .papers
        }
        if containsAny(joined, ["book", "magazine", "comic", "binder", "library", "novel"]) {
            return .books
        }
        if containsAny(joined, ["cable", "wire", "charger", "phone", "laptop", "keyboard", "mouse", "headphone", "electronics", "remote", "camera", "gadget", "usb", "adapter", "computer"]) {
            return .tech
        }
        if containsAny(joined, ["toy", "plush", "doll", "lego", "game", "puzzle", "teddy", "figurine", "ball"]) {
            return .toys
        }
        if containsAny(joined, ["shampoo", "soap", "lotion", "cosmetic", "toothbrush", "towel", "perfume", "makeup", "skincare", "bathroom", "mirror"]) {
            return .bathroom
        }
        if containsAny(joined, ["screen", "screenshot", "app", "monitor"]) {
            return .digital
        }
        return .decor
    }

    private func containsAny(_ text: String, _ keywords: [String]) -> Bool {
        keywords.contains { text.contains($0) }
    }

    private func generateFarewellCaption(label: String, category: ItemCategory) async -> String {
        #if canImport(FoundationModels)
        if case .available = SystemLanguageModel.default.availability {
            do {
                let session = LanguageModelSession(
                    instructions: """
                    You are Kip, a witty, warm, reformed-hoarder hermit crab mascot in the decluttering app Unstuff.
                    Write a playful 3-to-6 word farewell caption for an item the user is letting go of.
                    No hashtags, no quotation marks, no emojis.
                    """
                )
                let prompt = "Write a 3-to-6 word farewell for letting go of: \(label) (category: \(category.displayName))."
                let response = try await session.respond(to: prompt)
                let cleaned = response.content
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .replacingOccurrences(of: "\"", with: "")
                if !cleaned.isEmpty && cleaned.count <= 56 {
                    return cleaned
                }
            } catch {
                // Fall back gracefully when model is busy or unavailable
            }
        }
        #endif
        return fallbackCaption(for: category)
    }

    private func fallbackCaption(for category: ItemCategory) -> String {
        switch category {
        case .clothes: "Closet space officially reclaimed."
        case .kitchen: "Drawer closes smoothly now."
        case .papers: "Goodbye, mystery paper stack."
        case .books: "Onto its next reader."
        case .tech: "RIP, mystery backup cable."
        case .toys: "Ready for new adventures."
        case .decor: "Instant visual breathing room."
        case .bathroom: "Countertop finally sparkles."
        case .digital: "Digital fog cleared out."
        }
    }
}
