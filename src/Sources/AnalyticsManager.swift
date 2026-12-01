import Foundation
import Combine

public struct TypingAttemptRecord: Identifiable, Codable, Equatable {
    public let id: UUID
    public let timestamp: Date
    public let passageId: String
    public let passageTitle: String
    public let passageCategory: String
    public let strictMode: Bool
    public let configuredMinutes: Int
    public let timeTakenSeconds: Int
    public let totalSourceWords: Int
    public let totalTypedWords: Int
    public let totalKeyDepressions: Int
    public let backspaceCount: Int
    public let grossWPM: Double
    public let netWPM: Double
    public let errorPercentage: Double
    public let fullMistakes: Double
    public let halfMistakes: Double
    public let totalMistakes: Double
    public let omissions: Int
    public let substitutions: Int
    public let additions: Int
    public let halfMistakeCount: Int
    public let isQualified: Bool
}

public final class TypingAnalyticsStore: ObservableObject {
    public static let shared = TypingAnalyticsStore()

    @Published public private(set) var records: [TypingAttemptRecord] = []

    private let fileURL: URL

    private init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = appSupport.appendingPathComponent("Keystroke Forge", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("typing_history.json")
        load()
    }

    public func recordAttempt(
        passage: SSCPassageItem,
        result: SSCEvaluationResult,
        strictMode: Bool,
        configuredMinutes: Int
    ) {
        let omissions = result.tokens.filter { $0.type == .omission }.count
        let substitutions = result.tokens.filter { $0.type == .substitution }.count
        let additions = result.tokens.filter { $0.type == .addition }.count
        let halfCount = result.tokens.filter { $0.type == .halfMistake }.count

        let entry = TypingAttemptRecord(
            id: UUID(),
            timestamp: Date(),
            passageId: passage.id,
            passageTitle: passage.title,
            passageCategory: passage.category,
            strictMode: strictMode,
            configuredMinutes: configuredMinutes,
            timeTakenSeconds: result.timeTakenSeconds,
            totalSourceWords: result.totalSourceWords,
            totalTypedWords: result.totalTypedWords,
            totalKeyDepressions: result.totalKeyDepressions,
            backspaceCount: result.backspaceCount,
            grossWPM: result.grossWPM,
            netWPM: result.netWPM,
            errorPercentage: result.errorPercentage,
            fullMistakes: result.fullMistakes,
            halfMistakes: result.halfMistakes,
            totalMistakes: result.totalMistakes,
            omissions: omissions,
            substitutions: substitutions,
            additions: additions,
            halfMistakeCount: halfCount,
            isQualified: result.isQualified
        )

        records.insert(entry, at: 0)
        save()
    }

    public func deleteRecord(id: UUID) {
        records.removeAll { $0.id == id }
        save()
    }

    public func clearAll() {
        records.removeAll()
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([TypingAttemptRecord].self, from: data) {
            self.records = decoded.sorted { $0.timestamp > $1.timestamp }
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(records) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    // MARK: - Computed Analytics & Diagnostics

    public var totalTests: Int { records.count }

    public var totalPracticeSeconds: Int {
        records.reduce(0) { $0 + $1.timeTakenSeconds }
    }

    public var averageNetWPM: Double {
        guard !records.isEmpty else { return 0 }
        return records.reduce(0.0) { $0 + $1.netWPM } / Double(records.count)
    }

    public var averageGrossWPM: Double {
        guard !records.isEmpty else { return 0 }
        return records.reduce(0.0) { $0 + $1.grossWPM } / Double(records.count)
    }

    public var bestNetWPM: Double {
        records.map(\.netWPM).max() ?? 0
    }

    public var averageErrorPercentage: Double {
        guard !records.isEmpty else { return 0 }
        return records.reduce(0.0) { $0 + $1.errorPercentage } / Double(records.count)
    }

    public var bestErrorPercentage: Double {
        records.map(\.errorPercentage).min() ?? 0
    }

    public var qualificationRate: Double {
        guard !records.isEmpty else { return 0 }
        let qualified = records.filter(\.isQualified).count
        return (Double(qualified) / Double(records.count)) * 100.0
    }

    public var averageBackspaces: Double {
        guard !records.isEmpty else { return 0 }
        return Double(records.reduce(0) { $0 + $1.backspaceCount }) / Double(records.count)
    }

    /// Chronological (oldest -> newest) slice of up to last 20 attempts for trend charts
    public var chronologicalRecent: [TypingAttemptRecord] {
        Array(records.prefix(20).reversed())
    }

    /// Compares average of latest 3 tests vs earlier tests
    public var wpmTrendDelta: Double? {
        guard records.count >= 4 else { return nil }
        let recent = records.prefix(3)
        let older = records.dropFirst(3)
        let recentAvg = recent.reduce(0.0) { $0 + $1.netWPM } / Double(recent.count)
        let olderAvg = older.reduce(0.0) { $0 + $1.netWPM } / Double(older.count)
        return recentAvg - olderAvg
    }

    public var errorTrendDelta: Double? {
        guard records.count >= 4 else { return nil }
        let recent = records.prefix(3)
        let older = records.dropFirst(3)
        let recentAvg = recent.reduce(0.0) { $0 + $1.errorPercentage } / Double(recent.count)
        let olderAvg = older.reduce(0.0) { $0 + $1.errorPercentage } / Double(older.count)
        return recentAvg - olderAvg
    }

    public var totalOmissions: Int { records.reduce(0) { $0 + $1.omissions } }
    public var totalSubstitutions: Int { records.reduce(0) { $0 + $1.substitutions } }
    public var totalAdditions: Int { records.reduce(0) { $0 + $1.additions } }
    public var totalHalfMistakesCount: Int { records.reduce(0) { $0 + $1.halfMistakeCount } }

    public var weakestCategoryInsight: (headline: String, advice: String) {
        guard !records.isEmpty else {
            return ("No attempts recorded yet", "Complete and submit a typing test to unlock mistake diagnostics.")
        }
        let buckets: [(String, Int, String)] = [
            ("Word Omissions", totalOmissions, "Slow your eye-scan slightly at line wraps and avoid skipping short connectors (the, of, in, to)."),
            ("Word Substitutions", totalSubstitutions, "Focus on accurate spelling of administrative terms and numbers before pressing space."),
            ("Extra Word Additions", totalAdditions, "Avoid double-typing words after backspacing; verify the current phrase before continuing."),
            ("Punctuation & Case (Half Mistakes)", totalHalfMistakesCount, "Watch Shift-key timing for proper nouns/acronyms and trailing commas/hyphens.")
        ]
        let totalAll = buckets.reduce(0) { $0 + $1.1 }
        if totalAll == 0 {
            return ("Zero Mistakes Across All Tests", "Your accuracy is spotless! Try increasing speed or switching to 15-minute Strict Mode.")
        }
        guard let top = buckets.max(by: { $0.1 < $1.1 }) else {
            return ("Balanced Profile", "Keep practicing consistently.")
        }
        let share = Int(round((Double(top.1) / Double(totalAll)) * 100.0))
        return ("Primary Bottleneck: \(top.0) (\(share)% of errors)", top.2)
    }
}
