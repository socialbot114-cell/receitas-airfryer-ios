import Foundation

struct CookStep: Codable, Hashable { let instruction: String; let minutes: Int }
struct CookingSession: Codable, Equatable {
    let recipeID: String
    var stepIndex: Int
    var timer: CookingTimer
}

struct Recipe: Codable, Identifiable, Hashable {
    let id: String; let name: String; let description: String; let category: String
    let mainIngredient: String; let minutes: Int; let temperature: Int; let servings: Int
    let calories: Int; let difficulty: String; let preheat: Bool; let turn: Bool
    let ingredients: [String]; let pantryKeys: [String]; let steps: [CookStep]
    let healthy: Bool; let imageName: String?
}
struct GuideItem: Codable, Hashable { let name: String; let cut: String; let temperature: Int; let time: String; let tip: String }
struct RecipePayload: Codable { let recipes: [Recipe]; let guide: [GuideItem] }

extension String {
    var normalized: String { folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current).trimmingCharacters(in: .whitespacesAndNewlines) }
}

struct CookingTimer: Codable, Equatable {
    private(set) var duration: Int
    private(set) var remainingSeconds: Int
    private(set) var endDate: Date?

    init(duration: Int) {
        self.duration = max(0, duration)
        remainingSeconds = max(0, duration)
    }

    var isRunning: Bool { endDate != nil && remainingSeconds > 0 }

    func remaining(at date: Date) -> Int {
        guard let endDate else { return remainingSeconds }
        return max(0, Int(ceil(endDate.timeIntervalSince(date))))
    }

    mutating func start(at date: Date) {
        guard remainingSeconds > 0 else { return }
        endDate = date.addingTimeInterval(TimeInterval(remainingSeconds))
    }

    mutating func pause(at date: Date) {
        remainingSeconds = remaining(at: date)
        endDate = nil
    }

    mutating func reset(startingAt date: Date? = nil) {
        remainingSeconds = duration
        endDate = date.map { $0.addingTimeInterval(TimeInterval(duration)) }
    }

    /// Adds cooking time. A finished timer starts again with the extra time.
    mutating func add(seconds: Int, at date: Date) {
        guard seconds > 0 else { return }
        let wasRunning = isRunning
        let wasFinished = remaining(at: date) == 0
        remainingSeconds = remaining(at: date) + seconds
        duration = max(duration + seconds, remainingSeconds)
        endDate = wasRunning || wasFinished ? date.addingTimeInterval(TimeInterval(remainingSeconds)) : nil
    }

    /// Fraction of the time still to run, from 1 (full) to 0 (done).
    var remainingFraction: Double {
        duration > 0 ? min(1, Double(remainingSeconds) / Double(duration)) : 0
    }

    @discardableResult
    mutating func refresh(at date: Date) -> Bool {
        guard endDate != nil else { return false }
        remainingSeconds = remaining(at: date)
        guard remainingSeconds == 0 else { return false }
        endDate = nil
        return true
    }
}
