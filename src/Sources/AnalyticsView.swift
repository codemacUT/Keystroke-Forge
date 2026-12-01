import SwiftUI

public struct AnalyticsView: View {
    @ObservedObject private var store = TypingAnalyticsStore.shared
    @State private var confirmClear: Bool = false

    public init() {}

    public var body: some View {
        ScrollView(showsIndicators: true) {
            VStack(alignment: .leading, spacing: 18) {
                topActionStrip

                if store.records.isEmpty {
                    emptyStateCard
                } else {
                    kpiSummaryRow
                    chartsRow
                    mistakeDiagnosticsCard
                    historyLogCard
                }
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SkeuoTheme.chassisDark)
    }

    // MARK: - Top Strip
    private var topActionStrip: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("PERFORMANCE ANALYTICS & PROGRESS TRACKER")
                    .font(.system(size: 13, weight: .black, design: .monospaced))
                    .foregroundColor(.white)
                Text("AUTOMATICALLY RECORDED ON EVERY TEST SUBMISSION • LOCAL PERSISTENT STORAGE")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.secondary)
            }
            Spacer()
            if !store.records.isEmpty {
                if confirmClear {
                    HStack(spacing: 8) {
                        Text("CONFIRM CLEAR?")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(SkeuoTheme.ledRed)
                        Button("YES") {
                            store.clearAll()
                            confirmClear = false
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Color.red.opacity(0.85)))

                        Button("CANCEL") {
                            confirmClear = false
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(.gray)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Color(white: 0.16)))
                    }
                } else {
                    Button(action: { confirmClear = true }) {
                        HStack(spacing: 6) {
                            Image(systemName: "trash")
                            Text("CLEAR HISTORY")
                        }
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(.gray)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color(white: 0.12)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.12), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(red: 0.08, green: 0.09, blue: 0.11))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(SkeuoTheme.metallicBevel, lineWidth: 1.1))
        )
    }

    // MARK: - Empty State
    private var emptyStateCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.xyaxis.line")
                .font(.system(size: 38))
                .foregroundColor(SkeuoTheme.ledCyan.opacity(0.75))
            Text("NO TYPING SESSIONS RECORDED YET")
                .font(.system(size: 13, weight: .black, design: .monospaced))
                .foregroundColor(.white)
            Text("Complete a typing test and click SUBMIT TEST (or let the timer finish) to automatically record WPM, Error %, and mistake diagnostics.")
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 520)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 56)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(red: 0.07, green: 0.08, blue: 0.10))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(SkeuoTheme.metallicBevel, lineWidth: 1.1))
        )
    }

    // MARK: - KPI Summary Row
    private var kpiSummaryRow: some View {
        HStack(spacing: 12) {
            kpiCard(
                title: "NET WPM (AVG / BEST)",
                value: String(format: "%.1f / %.1f", store.averageNetWPM, store.bestNetWPM),
                deltaText: store.wpmTrendDelta.map { String(format: "%+.1f WPM vs prior", $0) },
                deltaPositive: (store.wpmTrendDelta ?? 0) >= 0,
                subtitle: String(format: "AVG GROSS: %.1f WPM", store.averageGrossWPM),
                accent: SkeuoTheme.ledCyan
            )
            kpiCard(
                title: "ERROR % (AVG / BEST)",
                value: String(format: "%.2f%% / %.2f%%", store.averageErrorPercentage, store.bestErrorPercentage),
                deltaText: store.errorTrendDelta.map { String(format: "%+.2f%% vs prior", $0) },
                deltaPositive: (store.errorTrendDelta ?? 0) <= 0,
                subtitle: "TARGET: ≤ 5.00% (UR)",
                accent: store.averageErrorPercentage <= 5.0 ? SkeuoTheme.ledGreen : SkeuoTheme.ledAmber
            )
            kpiCard(
                title: "QUALIFICATION RATE",
                value: String(format: "%.0f%%", store.qualificationRate),
                deltaText: nil,
                deltaPositive: true,
                subtitle: "\(store.records.filter(\.isQualified).count) OF \(store.totalTests) PASSED",
                accent: store.qualificationRate >= 70 ? SkeuoTheme.ledGreen : Color.orange
            )
            kpiCard(
                title: "PRACTICE VOLUME",
                value: "\(store.totalTests) TESTS",
                deltaText: nil,
                deltaPositive: true,
                subtitle: "\(formatTotalDuration(store.totalPracticeSeconds)) • AVG \(Int(round(store.averageBackspaces))) BKSP",
                accent: Color.purple.opacity(0.9)
            )
        }
    }

    private func kpiCard(
        title: String,
        value: String,
        deltaText: String?,
        deltaPositive: Bool,
        subtitle: String,
        accent: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundColor(.gray)
            Text(value)
                .font(.system(size: 18, weight: .black, design: .monospaced))
                .foregroundColor(accent)
            if let delta = deltaText {
                Text(delta)
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(deltaPositive ? SkeuoTheme.ledGreen : SkeuoTheme.ledRed)
            } else {
                Text(subtitle)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            if deltaText != nil {
                Text(subtitle)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 0.08, green: 0.09, blue: 0.11)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(accent.opacity(0.45), lineWidth: 1.2))
    }

    // MARK: - Charts Row
    private var chartsRow: some View {
        let recent = store.chronologicalRecent
        return HStack(spacing: 14) {
            // WPM Trend Chart
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("SPEED PROGRESSION (LAST \(recent.count) TESTS)")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(.white)
                    Spacer()
                    legendDot(color: SkeuoTheme.ledCyan, text: "NET WPM")
                    legendDot(color: Color.white.opacity(0.45), text: "GROSS WPM")
                }

                wpmChart(records: recent)
                    .frame(height: 150)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 0.07, green: 0.08, blue: 0.10)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(SkeuoTheme.metallicBevel, lineWidth: 1))

            // Error % Trend Chart
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("ERROR % PROGRESSION (5% SSC CUTOFF)")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(.white)
                    Spacer()
                    legendDot(color: SkeuoTheme.ledAmber, text: "ERROR %")
                    legendDot(color: SkeuoTheme.ledRed, text: "5.0% LIMIT")
                }

                errorChart(records: recent)
                    .frame(height: 150)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 0.07, green: 0.08, blue: 0.10)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(SkeuoTheme.metallicBevel, lineWidth: 1))
        }
    }

    private func wpmChart(records: [TypingAttemptRecord]) -> some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let maxVal = max(45.0, (records.map(\.grossWPM).max() ?? 45.0) * 1.15)
            let minVal = 0.0
            let stepX = records.count > 1 ? w / CGFloat(records.count - 1) : 0

            ZStack {
                // Horizontal grid lines
                ForEach([0.25, 0.5, 0.75, 1.0], id: \.self) { frac in
                    Path { path in
                        let y = h * (1.0 - CGFloat(frac))
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: w, y: y))
                    }
                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
                }

                if records.count >= 2 {
                    // Gross WPM line
                    Path { path in
                        for (idx, rec) in records.enumerated() {
                            let x = CGFloat(idx) * stepX
                            let y = h - CGFloat((rec.grossWPM - minVal) / (maxVal - minVal)) * h
                            if idx == 0 { path.move(to: CGPoint(x: x, y: y)) }
                            else { path.addLine(to: CGPoint(x: x, y: y)) }
                        }
                    }
                    .stroke(Color.white.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))

                    // Net WPM line
                    Path { path in
                        for (idx, rec) in records.enumerated() {
                            let x = CGFloat(idx) * stepX
                            let y = h - CGFloat((rec.netWPM - minVal) / (maxVal - minVal)) * h
                            if idx == 0 { path.move(to: CGPoint(x: x, y: y)) }
                            else { path.addLine(to: CGPoint(x: x, y: y)) }
                        }
                    }
                    .stroke(SkeuoTheme.ledCyan, lineWidth: 2.2)
                }

                // Points
                ForEach(Array(records.enumerated()), id: \.element.id) { idx, rec in
                    let x = records.count > 1 ? CGFloat(idx) * stepX : w / 2
                    let y = h - CGFloat((rec.netWPM - minVal) / (maxVal - minVal)) * h
                    Circle()
                        .fill(SkeuoTheme.ledCyan)
                        .frame(width: 7, height: 7)
                        .position(x: x, y: y)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func errorChart(records: [TypingAttemptRecord]) -> some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let maxVal = max(10.0, (records.map(\.errorPercentage).max() ?? 10.0) * 1.15)
            let stepX = records.count > 1 ? w / CGFloat(records.count - 1) : 0
            let thresholdY = h - CGFloat(min(1.0, 5.0 / maxVal)) * h

            ZStack {
                ForEach([0.25, 0.5, 0.75, 1.0], id: \.self) { frac in
                    Path { path in
                        let y = h * (1.0 - CGFloat(frac))
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: w, y: y))
                    }
                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
                }

                // 5.0% SSC UR Threshold line
                Path { path in
                    path.move(to: CGPoint(x: 0, y: thresholdY))
                    path.addLine(to: CGPoint(x: w, y: thresholdY))
                }
                .stroke(SkeuoTheme.ledRed.opacity(0.75), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))

                if records.count >= 2 {
                    Path { path in
                        for (idx, rec) in records.enumerated() {
                            let x = CGFloat(idx) * stepX
                            let y = h - CGFloat(min(1.0, rec.errorPercentage / maxVal)) * h
                            if idx == 0 { path.move(to: CGPoint(x: x, y: y)) }
                            else { path.addLine(to: CGPoint(x: x, y: y)) }
                        }
                    }
                    .stroke(SkeuoTheme.ledAmber, lineWidth: 2.2)
                }

                ForEach(Array(records.enumerated()), id: \.element.id) { idx, rec in
                    let x = records.count > 1 ? CGFloat(idx) * stepX : w / 2
                    let y = h - CGFloat(min(1.0, rec.errorPercentage / maxVal)) * h
                    Circle()
                        .fill(rec.isQualified ? SkeuoTheme.ledGreen : SkeuoTheme.ledRed)
                        .frame(width: 7, height: 7)
                        .position(x: x, y: y)
                }
            }
        }
        .padding(.vertical, 6)
    }

    // MARK: - Mistake Diagnostics
    private var mistakeDiagnosticsCard: some View {
        let totalErrors = max(1, store.totalOmissions + store.totalSubstitutions + store.totalAdditions + store.totalHalfMistakesCount)
        let insight = store.weakestCategoryInsight

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("MISTAKE DISTRIBUTION & DIAGNOSTIC INSIGHT")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(.white)
                Spacer()
                Text(insight.headline.uppercased())
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(SkeuoTheme.ledAmber)
            }

            HStack(spacing: 16) {
                mistakeBar("OMISSIONS (1.0)", count: store.totalOmissions, total: totalErrors, color: .red)
                mistakeBar("SUBSTITUTIONS (1.0)", count: store.totalSubstitutions, total: totalErrors, color: .orange)
                mistakeBar("ADDITIONS (1.0)", count: store.totalAdditions, total: totalErrors, color: .purple)
                mistakeBar("HALF MISTAKES (0.5)", count: store.totalHalfMistakesCount, total: totalErrors, color: .yellow)
            }

            HStack(spacing: 8) {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(SkeuoTheme.ledCyan)
                    .font(.system(size: 12))
                Text(insight.advice)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.white.opacity(0.85))
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color.black.opacity(0.45)))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 0.07, green: 0.08, blue: 0.10)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(SkeuoTheme.metallicBevel, lineWidth: 1))
    }

    private func mistakeBar(_ title: String, count: Int, total: Int, color: Color) -> some View {
        let ratio = CGFloat(count) / CGFloat(total)
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.gray)
                Spacer()
                Text("\(count)")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(color)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.6))
                    RoundedRectangle(cornerRadius: 4)
                        .fill(color.opacity(0.85))
                        .frame(width: max(4, geo.size.width * ratio))
                }
            }
            .frame(height: 8)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Session History Log
    private var historyLogCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SUBMISSION HISTORY (\(store.totalTests))")
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .foregroundColor(.white)

            ForEach(store.records) { rec in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(rec.passageTitle)
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                            if rec.strictMode {
                                Text("STRICT")
                                    .font(.system(size: 8, weight: .black, design: .monospaced))
                                    .foregroundColor(SkeuoTheme.ledAmber)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(RoundedRectangle(cornerRadius: 3).fill(SkeuoTheme.ledAmber.opacity(0.15)))
                            }
                        }
                        Text("\(formatDate(rec.timestamp)) • \(formatTotalDuration(rec.timeTakenSeconds)) • \(rec.totalKeyDepressions) KEYS • \(rec.backspaceCount) BKSP")
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(String(format: "%.1f NET WPM", rec.netWPM))
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundColor(SkeuoTheme.ledCyan)
                        Text(String(format: "GROSS %.1f", rec.grossWPM))
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundColor(.gray)
                    }

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(String(format: "%.2f%% ERR", rec.errorPercentage))
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundColor(rec.isQualified ? SkeuoTheme.ledGreen : SkeuoTheme.ledRed)
                        Text(String(format: "F:%.0f H:%.0f", rec.fullMistakes, rec.halfMistakes))
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundColor(.gray)
                    }
                    .frame(width: 90, alignment: .trailing)

                    Text(rec.isQualified ? "PASS" : "FAIL")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(rec.isQualified ? SkeuoTheme.ledGreen : SkeuoTheme.ledRed)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 4).fill((rec.isQualified ? SkeuoTheme.ledGreen : SkeuoTheme.ledRed).opacity(0.16)))

                    Button(action: { store.deleteRecord(id: rec.id) }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.gray.opacity(0.6))
                            .font(.system(size: 13))
                    }
                    .buttonStyle(.plain)
                    .help("Delete entry")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 7).fill(Color.black.opacity(0.4)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.white.opacity(0.08), lineWidth: 1))
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 0.07, green: 0.08, blue: 0.10)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(SkeuoTheme.metallicBevel, lineWidth: 1))
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .foregroundColor(.gray)
        }
    }

    private func formatTotalDuration(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%dm %02ds", mins, secs)
    }

    private func formatDate(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateStyle = .medium
        fmt.timeStyle = .short
        return fmt.string(from: date)
    }
}
