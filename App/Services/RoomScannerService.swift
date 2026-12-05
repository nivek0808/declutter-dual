import Foundation
import UIKit
import UnstuffCore
import Vision
#if canImport(FoundationModels)
import FoundationModels
#endif

struct RoomScanTask: Identifiable, Sendable, Equatable {
    let id = UUID()
    let title: String
    let action: String
    let estimatedMinutes: Int
    let category: ItemCategory
    let symbolName: String
}

struct RoomScanResult: Sendable {
    let detectedArea: String
    let tasks: [RoomScanTask]
}

struct ActiveScannedMission: Codable, Sendable, Equatable {
    let dayKey: String
    let title: String
    let action: String
    let estimatedMinutes: Int
    let categoryRaw: String
    let symbolName: String

    var category: ItemCategory {
        ItemCategory(rawValue: categoryRaw) ?? .decor
    }

    func toDailyMission(dayNumber: Int) -> DailyMission {
        DailyMission(
            dayNumber: dayNumber,
            chapter: MissionLibrary.chapter(forDay: dayNumber),
            title: title,
            actionPrompt: action,
            estimatedMinutes: estimatedMinutes,
            suggestedCategory: category,
            symbolName: symbolName
        )
    }
}

enum ActiveScannedMissionStore {
    private static let missionKey = "unstuff.activeScannedMission.v1"
    private static let beforeImageFileName = "unstuff_active_before.jpg"

    private static var beforeImageURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent(beforeImageFileName)
    }

    static func save(task: RoomScanTask, beforeImage: UIImage?, dayKey: String) {
        let record = ActiveScannedMission(
            dayKey: dayKey,
            title: task.title,
            action: task.action,
            estimatedMinutes: task.estimatedMinutes,
            categoryRaw: task.category.rawValue,
            symbolName: task.symbolName
        )
        if let data = try? JSONEncoder().encode(record) {
            UserDefaults.standard.set(data, forKey: missionKey)
        }
        if let beforeImage,
           let url = beforeImageURL,
           let jpeg = PhotoProcessor.processForLocalArchive(beforeImage) {
            try? jpeg.write(to: url, options: .atomic)
        }
    }

    static func load(forDayKey dayKey: String) -> ActiveScannedMission? {
        guard
            let data = UserDefaults.standard.data(forKey: missionKey),
            let record = try? JSONDecoder().decode(ActiveScannedMission.self, from: data),
            record.dayKey == dayKey
        else {
            return nil
        }
        return record
    }

    static func loadBeforeImage(forDayKey dayKey: String) -> UIImage? {
        guard load(forDayKey: dayKey) != nil,
              let url = beforeImageURL,
              let data = try? Data(contentsOf: url)
        else {
            return nil
        }
        return UIImage(data: data)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: missionKey)
        if let url = beforeImageURL {
            try? FileManager.default.removeItem(at: url)
        }
    }
}

/// 100% on-device "Where Do I Start?" AI Room Coach.
/// Combines Apple Vision object/scene classification with iOS 26 FoundationModels (Apple Intelligence)
/// to break clutter paralysis into 3 concrete 2-minute starter wins.
actor RoomScannerService {
    static let shared = RoomScannerService()

    private static let lastFreeScanKey = "unstuff.roomscan.lastFreeDate.v1"
    private static let freeWindowSeconds: TimeInterval = 7 * 24 * 60 * 60

    nonisolated func canScan(isPro: Bool) -> Bool {
        if isPro { return true }
        guard let lastDate = UserDefaults.standard.object(forKey: Self.lastFreeScanKey) as? Date else {
            return true
        }
        return Date().timeIntervalSince(lastDate) >= Self.freeWindowSeconds
    }

    nonisolated func daysUntilNextFreeScan() -> Int {
        guard let lastDate = UserDefaults.standard.object(forKey: Self.lastFreeScanKey) as? Date else {
            return 0
        }
        let elapsed = Date().timeIntervalSince(lastDate)
        let remaining = max(0, Self.freeWindowSeconds - elapsed)
        return max(1, Int(ceil(remaining / 86_400)))
    }

    nonisolated func recordScanUsed(isPro: Bool) {
        if !isPro {
            UserDefaults.standard.set(Date(), forKey: Self.lastFreeScanKey)
        }
    }

    func analyze(image: UIImage) async -> RoomScanResult {
        let labels = classifySceneAndObjects(image: image)
        let area = inferAreaTitle(from: labels)

        if let aiTasks = await generateTasksWithFoundationModels(labels: labels, area: area), aiTasks.count == 3 {
            return RoomScanResult(detectedArea: area, tasks: aiTasks)
        }

        let fallback = buildSmartVisionFallbackTasks(labels: labels)
        return RoomScanResult(detectedArea: area, tasks: fallback)
    }

    private func classifySceneAndObjects(image: UIImage) -> [String] {
        guard let cgImage = image.cgImage else { return [] }
        let request = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
            return (request.results ?? [])
                .filter { $0.confidence >= 0.16 }
                .prefix(12)
                .map { $0.identifier.lowercased().replacingOccurrences(of: "_", with: " ") }
        } catch {
            return []
        }
    }

    private func inferAreaTitle(from labels: [String]) -> String {
        let joined = labels.joined(separator: " ")
        if containsAny(joined, ["desk", "computer", "laptop", "keyboard", "office", "monitor"]) {
            return "Desk & Workspace"
        }
        if containsAny(joined, ["kitchen", "counter", "sink", "mug", "cup", "plate", "food", "bottle", "stove"]) {
            return "Kitchen & Counter"
        }
        if containsAny(joined, ["closet", "clothing", "shirt", "shoe", "wardrobe", "apparel", "laundry"]) {
            return "Closet & Clothes Pile"
        }
        if containsAny(joined, ["bed", "bedroom", "pillow", "nightstand", "lamp"]) {
            return "Bedroom & Nightstand"
        }
        if containsAny(joined, ["bathroom", "toilet", "shampoo", "towel", "mirror", "cosmetic"]) {
            return "Bathroom Counter"
        }
        if containsAny(joined, ["book", "shelf", "library", "sofa", "couch", "living"]) {
            return "Living Room & Shelves"
        }
        return "Your Clutter Spot"
    }

    private func generateTasksWithFoundationModels(labels: [String], area: String) async -> [RoomScanTask]? {
        #if canImport(FoundationModels)
        guard case .available = SystemLanguageModel.default.availability else { return nil }
        do {
            let session = LanguageModelSession(
                instructions: """
                You are Kip, a calm, encouraging decluttering coach.
                Given detected objects from a user's messy room photo, suggest EXACTLY 3 tiny, non-overwhelming 2-minute physical decluttering tasks to break decision paralysis.
                Output EXACTLY 3 lines in this exact pipe format (no numbering, no markdown, no emojis):
                Short Title | One crisp 2-minute action sentence | category
                Where category is one of: clothes, kitchen, papers, books, tech, toys, decor, bathroom.
                """
            )
            let labelList = labels.isEmpty ? "general household surfaces and clutter" : labels.prefix(8).joined(separator: ", ")
            let prompt = "Area: \(area). Detected items: \(labelList). Give 3 super easy 2-minute physical starter tasks."
            let response = try await session.respond(to: prompt)

            let lines = response.content
                .split(separator: "\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { $0.contains("|") }

            var parsed: [RoomScanTask] = []
            for line in lines.prefix(3) {
                let parts = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                guard parts.count >= 2 else { continue }
                let title = String(parts[0]).replacingOccurrences(of: "\"", with: "")
                let action = String(parts[1]).replacingOccurrences(of: "\"", with: "")
                let catRaw = parts.count >= 3 ? parts[2].lowercased() : "decor"
                let category = ItemCategory(rawValue: catRaw) ?? .decor
                guard !title.isEmpty, !action.isEmpty else { continue }
                parsed.append(
                    RoomScanTask(
                        title: title,
                        action: action,
                        estimatedMinutes: 2,
                        category: category,
                        symbolName: category.symbolName
                    )
                )
            }
            return parsed.count == 3 ? parsed : nil
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }

    private func buildSmartVisionFallbackTasks(labels: [String]) -> [RoomScanTask] {
        let joined = labels.joined(separator: " ")
        var tasks: [RoomScanTask] = []

        if containsAny(joined, ["mug", "cup", "bottle", "plate", "bowl", "food", "kitchen", "glass"]) {
            tasks.append(RoomScanTask(
                title: "Clear Stray Dishes & Bottles",
                action: "Grab any empty mugs, cups, or half-empty bottles in sight and clear the surface.",
                estimatedMinutes: 2,
                category: .kitchen,
                symbolName: "cup.and.saucer.fill"
            ))
        }
        if containsAny(joined, ["paper", "document", "mail", "receipt", "notebook", "cardboard", "box", "envelope"]) {
            tasks.append(RoomScanTask(
                title: "Recycle Loose Papers & Boxes",
                action: "Pull 5 old receipts, flyers, sticky notes, or empty boxes straight into recycling.",
                estimatedMinutes: 2,
                category: .papers,
                symbolName: "doc.text.fill"
            ))
        }
        if containsAny(joined, ["clothing", "shirt", "textile", "fabric", "shoe", "jacket", "bag", "laundry"]) {
            tasks.append(RoomScanTask(
                title: "Pull 3 Unworn Pieces",
                action: "Pick 3 stray clothes, worn socks, or bags from the pile that you never actually reach for.",
                estimatedMinutes: 2,
                category: .clothes,
                symbolName: "tshirt.fill"
            ))
        }
        if containsAny(joined, ["cable", "wire", "charger", "laptop", "computer", "keyboard", "electronics", "desk"]) {
            tasks.append(RoomScanTask(
                title: "Untangle Mystery Cords & Tech",
                action: "Grab 2 old chargers, dead batteries, or unused tech accessories off this surface.",
                estimatedMinutes: 2,
                category: .tech,
                symbolName: "cable.connector"
            ))
        }
        if containsAny(joined, ["book", "magazine", "shelf", "binder"]) {
            tasks.append(RoomScanTask(
                title: "Pass On 2 Finished Books",
                action: "Pull 2 magazines or books you've already read (or won't open) to donate.",
                estimatedMinutes: 2,
                category: .books,
                symbolName: "book.closed.fill"
            ))
        }
        if containsAny(joined, ["shampoo", "soap", "lotion", "cosmetic", "bathroom", "towel", "mirror"]) {
            tasks.append(RoomScanTask(
                title: "Toss Empty Counter Bottles",
                action: "Clear out 2 expired samples, dried-out products, or near-empty bottles.",
                estimatedMinutes: 2,
                category: .bathroom,
                symbolName: "drop.fill"
            ))
        }

        // Fill remaining slots up to 3 with universal zero-overwhelm physical starters
        let universalStarters: [RoomScanTask] = [
            RoomScanTask(
                title: "3-Item Obvious Trash Sweep",
                action: "Spot the 3 easiest wrappers, tags, or broken items in this view and toss them now.",
                estimatedMinutes: 2,
                category: .decor,
                symbolName: "trash.fill"
            ),
            RoomScanTask(
                title: "Clear One Hand-Sized Corner",
                action: "Pick just one small corner of this spot and clear everything off it until it breathes.",
                estimatedMinutes: 2,
                category: .decor,
                symbolName: "sparkles"
            ),
            RoomScanTask(
                title: "Grab 2 'Doesn't Belong Here' Items",
                action: "Pull 2 stray things that drifted here from another room — donate or put away immediately.",
                estimatedMinutes: 2,
                category: .decor,
                symbolName: "shippingbox.fill"
            )
        ]

        for starter in universalStarters where tasks.count < 3 {
            tasks.append(starter)
        }
        return Array(tasks.prefix(3))
    }

    private func containsAny(_ text: String, _ keywords: [String]) -> Bool {
        keywords.contains { text.contains($0) }
    }
}
