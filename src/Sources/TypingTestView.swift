import SwiftUI
import AppKit
import Combine

// MARK: - SSC CGL Evaluation Models

public struct DiffToken: Identifiable, Hashable {
    public let id = UUID()
    public enum TokenType {
        case correct
        case omission      // Missing word in input (Full mistake: 1.0)
        case substitution  // Misspelled/wrong word (Full mistake: 1.0)
        case addition      // Extra word in input (Full mistake: 1.0)
        case halfMistake   // Punctuation, capitalization, or spacing difference (Half mistake: 0.5)
    }
    
    public let type: TokenType
    public let sourceWord: String?
    public let typedWord: String?
    public let penalty: Double
    public let reason: String
}

public struct SSCEvaluationResult {
    public let totalSourceWords: Int
    public let totalTypedWords: Int
    public let totalKeyDepressions: Int
    public let fullMistakes: Double
    public let halfMistakes: Double
    public let totalMistakes: Double
    public let errorPercentage: Double
    public let grossWPM: Double
    public let netWPM: Double
    public let backspaceCount: Int
    public let timeTakenSeconds: Int
    public let tokens: [DiffToken]
    public let isQualified: Bool // SSC CGL cutoffs: <= 5% errors (UR), <= 7% (Reserved)
}

public struct SSCPassageItem: Identifiable, Codable {
    public let id: String
    public let title: String
    public let category: String
    public let text: String
}

// MARK: - Native Text Editor with Strict TCS iON Interception

public struct StrictTypingTextEditor: NSViewRepresentable {
    @Binding public var text: String
    public var isEditable: Bool
    public var onKeystroke: (Bool) -> Void // isBackspace
    public var onTextChange: () -> Void

    public class Coordinator: NSObject, NSTextViewDelegate {
        var parent: StrictTypingTextEditor

        init(_ parent: StrictTypingTextEditor) {
            self.parent = parent
        }

        public func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            self.parent.text = textView.string
            self.parent.onTextChange()
        }

        public func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            // Block undo, cut, copy, paste selectors
            let blockedCommands: [Selector] = [
                Selector(("undo:")),
                Selector(("redo:")),
                #selector(NSTextView.copy(_:)),
                #selector(NSTextView.cut(_:)),
                #selector(NSTextView.paste(_:)),
                #selector(NSTextView.pasteAsPlainText(_:)),
                #selector(NSTextView.selectAll(_:))
            ]
            if blockedCommands.contains(commandSelector) {
                return true // Handled / Blocked
            }
            return false
        }
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    public func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = false

        let textView = StrictCustomNSTextView()
        textView.delegate = context.coordinator
        textView.isEditable = isEditable
        textView.isSelectable = true
        textView.isRichText = false
        textView.allowsUndo = false
        
        // Disable macOS autocorrect, substitutions & spellcheck completely
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false

        textView.font = NSFont.monospacedSystemFont(ofSize: 15, weight: .regular)
        textView.textColor = NSColor(white: 0.95, alpha: 1.0)
        textView.backgroundColor = NSColor(red: 0.05, green: 0.055, blue: 0.065, alpha: 1.0)
        textView.drawsBackground = true
        textView.textContainerInset = NSSize(width: 14, height: 14)
        textView.insertionPointColor = NSColor(red: 0.0, green: 0.9, blue: 1.0, alpha: 1.0)
        
        textView.onKeystroke = onKeystroke

        scrollView.documentView = textView
        return scrollView
    }

    public func updateNSView(_ nsView: NSScrollView, context: Context) {
        if let textView = nsView.documentView as? StrictCustomNSTextView {
            if textView.string != text {
                textView.string = text
            }
            textView.isEditable = isEditable
            textView.onKeystroke = onKeystroke
        }
    }
}

public class StrictCustomNSTextView: NSTextView {
    public var onKeystroke: ((Bool) -> Void)?

    public override func keyDown(with event: NSEvent) {
        // Intercept and prevent shortcuts:
        // 1. Command/Ctrl + C, V, X, Z, A
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags.contains(.command) || flags.contains(.control) {
            let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
            if ["c", "v", "x", "z", "a"].contains(key) {
                // Strictly blocked!
                return
            }
        }

        // 2. Tab key (Block tab to avoid navigation away from textarea)
        if event.keyCode == 48 { // Tab
            return
        }

        // 3. Function keys F1 - F12
        if [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111].contains(event.keyCode) {
            return
        }

        // Check if backspace / delete
        let isBackspace = (event.keyCode == 51 || event.keyCode == 117)
        onKeystroke?(isBackspace)

        super.keyDown(with: event)
    }

    public override func menu(for event: NSEvent) -> NSMenu? {
        // Block right-click context menu (copy, paste, look up, etc.)
        return nil
    }

    public override func paste(_ sender: Any?) {
        // Block programmatic paste
    }

    public override func copy(_ sender: Any?) {
        // Block copy
    }

    public override func cut(_ sender: Any?) {
        // Block cut
    }
}

// MARK: - SSC CGL Diff & Error Calculation Engine

public class SSCEvaluationEngine {
    public static func evaluate(source: String, typed: String, durationSeconds: Int, backspaces: Int) -> SSCEvaluationResult {
        let cleanSource = source.replacingOccurrences(of: "\r\n", with: " ").replacingOccurrences(of: "\n", with: " ")
        let cleanTyped = typed.replacingOccurrences(of: "\r\n", with: " ").replacingOccurrences(of: "\n", with: " ")

        let sourceWords = cleanSource.split(separator: " ").map { String($0) }
        let typedWords = cleanTyped.split(separator: " ").map { String($0) }

        let n = sourceWords.count
        let m = typedWords.count

        // Word-level LCS (Longest Common Subsequence) dynamic programming
        var dp = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)

        for i in 1...max(1, n) {
            if n == 0 { break }
            for j in 1...max(1, m) {
                if m == 0 { break }
                if sourceWords[i - 1] == typedWords[j - 1] {
                    dp[i][j] = dp[i - 1][j - 1] + 1
                } else {
                    dp[i][j] = max(dp[i - 1][j], dp[i][j - 1])
                }
            }
        }

        // Backtrack to generate diff tokens
        var i = n
        var j = m
        var diffList: [DiffToken] = []

        while i > 0 || j > 0 {
            if i > 0 && j > 0 && sourceWords[i - 1] == typedWords[j - 1] {
                diffList.append(DiffToken(type: .correct, sourceWord: sourceWords[i - 1], typedWord: typedWords[j - 1], penalty: 0.0, reason: "Match"))
                i -= 1
                j -= 1
            } else if i > 0 && j > 0 && (dp[i - 1][j] == dp[i][j - 1]) {
                // Substitution or Half-Mistake check
                let sWord = sourceWords[i - 1]
                let tWord = typedWords[j - 1]
                
                let sNorm = sWord.lowercased().filter { $0.isLetter || $0.isNumber }
                let tNorm = tWord.lowercased().filter { $0.isLetter || $0.isNumber }

                if sNorm == tNorm {
                    // Same letters/numbers, differed only by capitalization or punctuation!
                    diffList.append(DiffToken(type: .halfMistake, sourceWord: sWord, typedWord: tWord, penalty: 0.5, reason: "Punctuation/Capitalization error"))
                } else {
                    // Full substitution mistake
                    diffList.append(DiffToken(type: .substitution, sourceWord: sWord, typedWord: tWord, penalty: 1.0, reason: "Word substitution"))
                }
                i -= 1
                j -= 1
            } else if j > 0 && (i == 0 || dp[i][j - 1] >= dp[i - 1][j]) {
                // Addition (Extra word in typed text)
                diffList.append(DiffToken(type: .addition, sourceWord: nil, typedWord: typedWords[j - 1], penalty: 1.0, reason: "Extra word added"))
                j -= 1
            } else if i > 0 {
                // Omission (Word in source missed in input)
                diffList.append(DiffToken(type: .omission, sourceWord: sourceWords[i - 1], typedWord: nil, penalty: 1.0, reason: "Omitted word"))
                i -= 1
            }
        }

        diffList.reverse()

        var fullMistakes: Double = 0.0
        var halfMistakes: Double = 0.0

        for tok in diffList {
            switch tok.type {
            case .correct:
                break
            case .omission, .substitution, .addition:
                fullMistakes += 1.0
            case .halfMistake:
                halfMistakes += 1.0
            }
        }

        let totalMistakes = fullMistakes + (0.5 * halfMistakes)
        let totalSourceWordsCount = max(1, n)
        let errorPercentage = min(100.0, (totalMistakes / Double(totalSourceWordsCount)) * 100.0)

        let totalKeyDepressions = typed.count
        let minutesTaken = max(0.1, Double(durationSeconds) / 60.0)
        let grossWPM = (Double(totalKeyDepressions) / 5.0) / minutesTaken
        let netWPM = max(0.0, grossWPM - (totalMistakes / minutesTaken))

        return SSCEvaluationResult(
            totalSourceWords: n,
            totalTypedWords: m,
            totalKeyDepressions: totalKeyDepressions,
            fullMistakes: fullMistakes,
            halfMistakes: halfMistakes,
            totalMistakes: totalMistakes,
            errorPercentage: errorPercentage,
            grossWPM: grossWPM,
            netWPM: netWPM,
            backspaceCount: backspaces,
            timeTakenSeconds: durationSeconds,
            tokens: diffList,
            isQualified: errorPercentage <= 7.0
        )
    }
}

// MARK: - Main TypingTestView Component

public struct TypingTestView: View {
    
    // Test Configurations
    @State private var timeRemaining: Int = 15 * 60 // 15:00 minutes
    @State private var isTestRunning: Bool = false
    @State private var isTestCompleted: Bool = false
    @State private var strictExamMode: Bool = true // Hides live key counter like real TCS iON
    @State private var selectedDurationMinutes: Int = 15 // 5, 10, 15
    @State private var passages: [SSCPassageItem] = []
    @State private var currentPassageIndex: Int = 0

    // Typing State
    @State private var typedText: String = ""
    @State private var totalKeyDepressions: Int = 0
    @State private var backspaceCount: Int = 0
    @State private var timerSubscription: AnyCancellable?
    
    // Evaluation Result
    @State private var evalResult: SSCEvaluationResult?
    @State private var activeDiffFilter: String = "ALL" // ALL, MISTAKES, CORRECT
    @ObservedObject private var analytics = TypingAnalyticsStore.shared
    @State private var showAnalytics: Bool = false
    @State private var showAddPassageSheet: Bool = false
    @State private var newPassageTitle: String = ""
    @State private var newPassageCategory: String = "Custom Practice"
    @State private var newPassageText: String = "" 

    public init() {}

    private var currentPassage: SSCPassageItem {
        if passages.indices.contains(currentPassageIndex) {
            return passages[currentPassageIndex]
        }
        return SSCPassageItem(
            id: "default",
            title: "Digital Public Infrastructure",
            category: "General",
            text: "Over the past decade, India's Digital Public Infrastructure (DPI) has emerged as a transformative pillar of inclusive economic growth. Anchored by Aadhaar, the Unified Payments Interface (UPI), and DigiLocker, this interoperable architecture has reduced transaction costs for over 1.4 billion citizens while bringing formal financial services to previously unbanked rural households."
        )
    }

    public var body: some View {
        ZStack {
            SkeuoTheme.chassisDark.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top TCS iON Exam Header Bar
                examHeaderBar

                if showAnalytics {
                    AnalyticsView()
                        .transition(.opacity)
                } else if isTestCompleted, let result = evalResult {
                    // Post-Submission Evaluation & Diff Review Screen
                    postSubmissionResultsView(result)
                        .transition(.opacity)
                } else {
                    // Live TCS iON Exam Split Screen Layout
                    tcsIonSplitScreenLayout
                        .transition(.opacity)
                }
            }
        }
        .onAppear {
            loadPassages()
        }
        .sheet(isPresented: $showAddPassageSheet) {
            addPassageSheetView
        }
    }

    // MARK: - TCS iON Top Exam Header Bar
    private var examHeaderBar: some View {
        HStack(spacing: 16) {
            // Exam Title & Category Badge
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(red: 0.15, green: 0.16, blue: 0.18))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(SkeuoTheme.metallicBevel, lineWidth: 1))
                        .frame(width: 32, height: 32)
                    Image(systemName: "desktopcomputer")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(SkeuoTheme.ledCyan)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("// TCS iON EXAM SIMULATOR")
                            .font(.system(size: 12, weight: .black, design: .monospaced))
                            .foregroundColor(.white)
                        Text("STRICT MODE")
                            .font(.system(size: 8, weight: .heavy, design: .monospaced))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.red.opacity(0.85))
                            .foregroundColor(.white)
                            .cornerRadius(3)
                    }
                    Text(currentPassage.title)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.gray)
                }
            }

            Spacer()

            // Passage Selector
            if !isTestRunning && !isTestCompleted {
                Menu {
                    ForEach(passages.indices, id: \.self) { idx in
                        Button(action: {
                            currentPassageIndex = idx
                            resetTest()
                        }) {
                            Text("\(idx + 1). \(passages[idx].title) (\(passages[idx].text.count) chars)")
                        }
                    }
                    Divider()
                    Button(action: {
                        newPassageTitle = ""
                        newPassageCategory = "Custom Practice"
                        newPassageText = ""
                        showAddPassageSheet = true
                    }) {
                        Label("Add Custom Passage...", systemImage: "plus.circle")
                    }
                    if currentPassage.id.hasPrefix("custom-") {
                        Button(role: .destructive, action: {
                            deleteCurrentCustomPassage()
                        }) {
                            Label("Delete Current Custom Passage", systemImage: "trash")
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.text.fill")
                            .font(.system(size: 10))
                        Text("PASSAGE: \(currentPassageIndex + 1)/\(passages.count)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(red: 0.12, green: 0.13, blue: 0.15))
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(SkeuoTheme.metallicBevel, lineWidth: 1))
                    .foregroundColor(.white)
                }
                .menuStyle(.borderlessButton)

                Button(action: {
                    newPassageTitle = ""
                    newPassageCategory = "Custom Practice"
                    newPassageText = ""
                    showAddPassageSheet = true
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .bold))
                        Text("ADD")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                    }
                    .foregroundColor(SkeuoTheme.ledCyan)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Color(red: 0.12, green: 0.13, blue: 0.15))
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(SkeuoTheme.ledCyan.opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Import or paste a custom practice passage")

                // Timer Duration Selector
                Picker("", selection: $selectedDurationMinutes) {
                    Text("5 MIN").tag(5)
                    Text("10 MIN").tag(10)
                    Text("15 MIN (EXAM)").tag(15)
                }
                .pickerStyle(.segmented)
                .frame(width: 200)
                .onChange(of: selectedDurationMinutes) { newMin in
                    timeRemaining = newMin * 60
                }
            }

            // Live Key Depressions Counter (Can be toggled)
            if !strictExamMode || isTestCompleted {
                HStack(spacing: 6) {
                    Text("STROKES:")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(.secondary)
                    Text("\(totalKeyDepressions)")
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                        .foregroundColor(SkeuoTheme.ledCyan)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.black.opacity(0.4))
                .cornerRadius(6)
            }

            // 15:00 Countdown Digital Display
            HStack(spacing: 8) {
                Image(systemName: "clock.fill")
                    .font(.system(size: 13))
                    .foregroundColor(timeRemaining < 60 ? Color.red : SkeuoTheme.ledCyan)

                Text(formatTime(timeRemaining))
                    .font(.system(size: 18, weight: .black, design: .monospaced))
                    .foregroundColor(timeRemaining < 60 ? Color.red : .white)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(red: 0.04, green: 0.05, blue: 0.06))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(timeRemaining < 60 ? AnyShapeStyle(Color.red.opacity(0.8)) : AnyShapeStyle(SkeuoTheme.metallicBevel), lineWidth: 1.2))
            )

            // Submit / Reset Button
            if isTestRunning {
                Button(action: {
                    finishTest()
                }) {
                    Text("SUBMIT TEST")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color(red: 0.15, green: 0.45, blue: 0.25))
                        .cornerRadius(6)
                        .shadow(color: Color.green.opacity(0.3), radius: 4)
                }
                .buttonStyle(.plain)
            } else if isTestCompleted {
                Button(action: {
                    resetTest()
                }) {
                    Text("TAKE NEW TEST")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color(red: 0.15, green: 0.35, blue: 0.65))
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
            }

            Button(action: {
                withAnimation(.easeInOut(duration: 0.15)) {
                    showAnalytics.toggle()
                }
            }) {
                HStack(spacing: 6) {
                    Image(systemName: showAnalytics ? "keyboard" : "chart.xyaxis.line")
                        .font(.system(size: 11, weight: .bold))
                    Text(showAnalytics ? "SIMULATOR" : "ANALYTICS (\(analytics.totalTests))")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                }
                .foregroundColor(showAnalytics ? .black : SkeuoTheme.ledCyan)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(showAnalytics ? SkeuoTheme.ledCyan : Color(red: 0.12, green: 0.14, blue: 0.17))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(SkeuoTheme.ledCyan.opacity(0.6), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color(red: 0.08, green: 0.09, blue: 0.11))
        .overlay(Rectangle().frame(height: 1).foregroundColor(Color.white.opacity(0.12)), alignment: .bottom)
    }

    // MARK: - TCS iON Split-Pane Layout
    private var tcsIonSplitScreenLayout: some View {
        VStack(spacing: 0) {
            // TOP BOX: Read-Only Source Passage (~2,000 chars)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 8, height: 8)
                        Text("MASTER TEXT PASSAGE (READ-ONLY • NO AUTO-SCROLL)")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(.white.opacity(0.85))
                    }
                    Spacer()
                    Text("Total Chars: \(currentPassage.text.count)  •  Words: \(currentPassage.text.split(separator: " ").count)")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                // Scrollable Monospace Source Passage Container
                ScrollView(.vertical, showsIndicators: true) {
                    Text(currentPassage.text)
                        .font(.system(size: 14, weight: .regular, design: .monospaced))
                        .lineSpacing(6)
                        .foregroundColor(Color(white: 0.92))
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.disabled) // Completely disable selection and copying
                }
                .background(Color(red: 0.06, green: 0.065, blue: 0.075))
                .cornerRadius(8)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.12), lineWidth: 1))
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .frame(maxHeight: .infinity)

            // Divider Bar with Split Controls
            HStack(spacing: 14) {
                Rectangle().frame(height: 1).foregroundColor(Color.white.opacity(0.12))
                HStack(spacing: 8) {
                    Image(systemName: "keyboard.fill")
                        .font(.system(size: 11))
                        .foregroundColor(SkeuoTheme.ledCyan)
                    Text("CANDIDATE INPUT CONSOLE (NO SPELLCHECK • ZERO LIVE HIGHLIGHTING)")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(.white.opacity(0.75))
                }
                Rectangle().frame(height: 1).foregroundColor(Color.white.opacity(0.12))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)

            // BOTTOM BOX: Strict Candidate Input Area
            VStack(alignment: .leading, spacing: 6) {
                StrictTypingTextEditor(
                    text: $typedText,
                    isEditable: !isTestCompleted,
                    onKeystroke: { isBackspace in
                        if !isTestRunning && !isTestCompleted {
                            startTest()
                        }
                        totalKeyDepressions += 1
                        if isBackspace {
                            backspaceCount += 1
                        }
                    },
                    onTextChange: {
                        if !isTestRunning && !isTestCompleted && !typedText.isEmpty {
                            startTest()
                        }
                    }
                )
                .background(Color(red: 0.04, green: 0.045, blue: 0.055))
                .cornerRadius(8)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(isTestRunning ? SkeuoTheme.ledCyan.opacity(0.6) : Color.white.opacity(0.12), lineWidth: 1.2))
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            .frame(maxHeight: .infinity)
        }
    }

    // MARK: - Post-Submission Diff & SSC Evaluation Screen
    private func postSubmissionResultsView(_ res: SSCEvaluationResult) -> some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(spacing: 20) {
                // Score Summary Banner
                HStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text("TEST COMPLETED")
                                .font(.system(size: 12, weight: .black, design: .monospaced))
                                .foregroundColor(.secondary)
                            Text(res.isQualified ? "QUALIFIED (<= 7%)" : "DISQUALIFIED (> 7%)")
                                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(res.isQualified ? Color.green.opacity(0.8) : Color.red.opacity(0.8))
                                .foregroundColor(.white)
                                .cornerRadius(4)
                        }
                        HStack(alignment: .lastTextBaseline, spacing: 6) {
                            Text(String(format: "%.2f%%", res.errorPercentage))
                                .font(.system(size: 38, weight: .black, design: .monospaced))
                                .foregroundColor(res.isQualified ? Color.green : Color.red)
                            Text("ERROR RATE")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                        Text("Formula: (Full Mistakes + 0.5 × Half Mistakes) / Total Source Words × 100")
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundColor(.gray)
                    }

                    Spacer()

                    // Metric Cards
                    metricCard(title: "NET WPM", value: String(format: "%.1f", res.netWPM), color: SkeuoTheme.ledCyan)
                    metricCard(title: "GROSS WPM", value: String(format: "%.1f", res.grossWPM), color: .white)
                    metricCard(title: "KEY STROKES", value: "\(res.totalKeyDepressions)", color: .white)
                    metricCard(title: "BACKSPACES", value: "\(res.backspaceCount)", color: .orange)
                    metricCard(title: "FULL ERRORS", value: String(format: "%.0f", res.fullMistakes), color: .red)
                    metricCard(title: "HALF ERRORS", value: String(format: "%.0f", res.halfMistakes), color: .yellow)
                }
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(red: 0.08, green: 0.09, blue: 0.11))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(SkeuoTheme.metallicBevel, lineWidth: 1.2))
                )
                .padding(.horizontal, 20)
                .padding(.top, 16)

                // Detailed Diff Viewer Filter Tabs
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        HStack(spacing: 8) {
                            Image(systemName: "highlighter")
                                .foregroundColor(SkeuoTheme.ledCyan)
                            Text("POST-EXAM DIFF & ERROR HIGHLIGHTER")
                                .font(.system(size: 11, weight: .black, design: .monospaced))
                                .foregroundColor(.white)
                        }

                        Spacer()

                        // Filter Buttons
                        HStack(spacing: 8) {
                            diffLegendPill(title: "ALL TOKENS", count: res.tokens.count, color: .gray, filter: "ALL")
                            diffLegendPill(title: "OMISSIONS", count: res.tokens.filter { $0.type == .omission }.count, color: .red, filter: "OMISSION")
                            diffLegendPill(title: "SUBSTITUTIONS", count: res.tokens.filter { $0.type == .substitution }.count, color: .orange, filter: "SUBSTITUTION")
                            diffLegendPill(title: "HALF MISTAKES", count: res.tokens.filter { $0.type == .halfMistake }.count, color: .yellow, filter: "HALF")
                        }
                    }

                    // Rendered Flow Layout of Tokens
                    ScrollView(.vertical, showsIndicators: true) {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            WrappingHStack(tokens: filteredTokens(res.tokens))
                        }
                        .padding(14)
                    }
                    .frame(minHeight: 280, maxHeight: 400)
                    .background(Color(red: 0.04, green: 0.045, blue: 0.055))
                    .cornerRadius(8)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.12), lineWidth: 1))
                }
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(red: 0.08, green: 0.09, blue: 0.11))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(SkeuoTheme.metallicBevel, lineWidth: 1.2))
                )
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
    }

    private func metricCard(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 20, weight: .black, design: .monospaced))
                .foregroundColor(color)
            Text(title)
                .font(.system(size: 8, weight: .heavy, design: .monospaced))
                .foregroundColor(.secondary)
        }
        .frame(minWidth: 70)
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.35))
        .cornerRadius(6)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func diffLegendPill(title: String, count: Int, color: Color, filter: String) -> some View {
        Button(action: {
            activeDiffFilter = filter
        }) {
            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text("\(title) (\(count))")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(activeDiffFilter == filter ? .white : .gray)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(activeDiffFilter == filter ? color.opacity(0.25) : Color.black.opacity(0.3))
            .cornerRadius(4)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(activeDiffFilter == filter ? color : Color.white.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func filteredTokens(_ tokens: [DiffToken]) -> [DiffToken] {
        switch activeDiffFilter {
        case "OMISSION":
            return tokens.filter { $0.type == .omission }
        case "SUBSTITUTION":
            return tokens.filter { $0.type == .substitution }
        case "HALF":
            return tokens.filter { $0.type == .halfMistake }
        default:
            return tokens
        }
    }

    // MARK: - Test Lifecycle Logic
    private func startTest() {
        guard !isTestRunning else { return }
        isTestRunning = true
        isTestCompleted = false
        timeRemaining = selectedDurationMinutes * 60

        timerSubscription = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { _ in
                if timeRemaining > 0 {
                    timeRemaining -= 1
                } else {
                    finishTest()
                }
            }
    }

    private func finishTest() {
        timerSubscription?.cancel()
        timerSubscription = nil
        isTestRunning = false
        isTestCompleted = true

        let durationUsed = (selectedDurationMinutes * 60) - timeRemaining
        let result = SSCEvaluationEngine.evaluate(
            source: currentPassage.text,
            typed: typedText,
            durationSeconds: max(1, durationUsed),
            backspaces: backspaceCount
        )
        evalResult = result
        analytics.recordAttempt(
            passage: currentPassage,
            result: result,
            strictMode: strictExamMode,
            configuredMinutes: selectedDurationMinutes
        )
        SkeuoSoundEngine.shared.playSuccessChime()
    }

    private func resetTest() {
        timerSubscription?.cancel()
        timerSubscription = nil
        isTestRunning = false
        isTestCompleted = false
        typedText = ""
        totalKeyDepressions = 0
        backspaceCount = 0
        timeRemaining = selectedDurationMinutes * 60
        evalResult = nil
    }

    private func formatTime(_ sec: Int) -> String {
        let m = sec / 60
        let s = sec % 60
        return String(format: "%02d:%02d", m, s)
    }

    private var customPassagesFileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = appSupport.appendingPathComponent("Keystroke Forge", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("custom_passages.json")
    }

    private func loadCustomPassages() -> [SSCPassageItem] {
        guard let data = try? Data(contentsOf: customPassagesFileURL),
              let items = try? JSONDecoder().decode([SSCPassageItem].self, from: data) else {
            return []
        }
        return items
    }

    private func saveCustomPassages(_ items: [SSCPassageItem]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        if let data = try? encoder.encode(items) {
            try? data.write(to: customPassagesFileURL, options: .atomic)
        }
    }

    private func loadPassages() {
        var combined: [SSCPassageItem] = []
        if let url = Bundle.main.url(forResource: "ssc_passages", withExtension: "json") ??
            Bundle.main.url(forResource: "ssc_passages", withExtension: "json", subdirectory: "Resources") ??
            URL(string: "file://\(FileManager.default.currentDirectoryPath)/src/Resources/ssc_passages.json") {
            if let data = try? Data(contentsOf: url),
               let items = try? JSONDecoder().decode([SSCPassageItem].self, from: data) {
                combined.append(contentsOf: items)
            }
        }
        combined.append(contentsOf: loadCustomPassages())
        if !combined.isEmpty {
            self.passages = combined
        }
    }

    private func addCustomPassage() {
        let trimmedText = newPassageText
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }

        let title = newPassageTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Custom Passage \(loadCustomPassages().count + 1)"
            : newPassageTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let cat = newPassageCategory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Custom Practice"
            : newPassageCategory.trimmingCharacters(in: .whitespacesAndNewlines)

        let item = SSCPassageItem(
            id: "custom-\(UUID().uuidString.prefix(8))",
            title: title,
            category: cat,
            text: trimmedText
        )
        var existingCustom = loadCustomPassages()
        existingCustom.append(item)
        saveCustomPassages(existingCustom)

        passages.append(item)
        currentPassageIndex = max(0, passages.count - 1)
        showAddPassageSheet = false
        resetTest()
    }

    private func deleteCurrentCustomPassage() {
        let idToRemove = currentPassage.id
        guard idToRemove.hasPrefix("custom-") else { return }
        var existingCustom = loadCustomPassages()
        existingCustom.removeAll { $0.id == idToRemove }
        saveCustomPassages(existingCustom)
        passages.removeAll { $0.id == idToRemove }
        currentPassageIndex = 0
        resetTest()
    }

    private func importTxtFile() {
        let panel = NSOpenPanel()
        panel.title = "Import Custom Passage (.txt)"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedFileTypes = ["txt", "md", "text"]
        if panel.runModal() == .OK, let url = panel.url,
           let content = try? String(contentsOf: url, encoding: .utf8) {
            if newPassageTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                newPassageTitle = url.deletingPathExtension().lastPathComponent
            }
            newPassageText = content
        }
    }

    private var addPassageSheetView: some View {
        let charCount = newPassageText.trimmingCharacters(in: .whitespacesAndNewlines).count
        let wordCount = newPassageText.split(whereSeparator: { $0.isWhitespace }).count

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("ADD CUSTOM PRACTICE PASSAGE")
                    .font(.system(size: 13, weight: .black, design: .monospaced))
                    .foregroundColor(.white)
                Spacer()
                Button(action: importTxtFile) {
                    HStack(spacing: 5) {
                        Image(systemName: "folder")
                        Text("LOAD .TXT FILE...")
                    }
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(SkeuoTheme.ledCyan)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color(white: 0.14)))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(SkeuoTheme.ledCyan.opacity(0.5), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("TITLE")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.gray)
                    TextField("e.g. SSC Mock #12 - Fiscal Policy", text: $newPassageTitle)
                        .textFieldStyle(.roundedBorder)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("CATEGORY")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.gray)
                    TextField("Custom Practice", text: $newPassageCategory)
                        .textFieldStyle(.roundedBorder)
                }
                .frame(width: 200)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("PASSAGE TEXT (RECOMMENDED ~1,950–2,050 CHARS)")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.gray)
                    Spacer()
                    Text("\(charCount) CHARS • \(wordCount) WORDS")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundColor(charCount >= 1800 ? SkeuoTheme.ledGreen : SkeuoTheme.ledAmber)
                }
                TextEditor(text: $newPassageText)
                    .font(.system(size: 13, design: .monospaced))
                    .frame(minHeight: 240)
                    .padding(6)
                    .background(Color(red: 0.06, green: 0.07, blue: 0.09))
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(SkeuoTheme.metallicBevel, lineWidth: 1))
            }

            HStack {
                Spacer()
                Button("CANCEL") {
                    showAddPassageSheet = false
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(.gray)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color(white: 0.16)))

                Button("SAVE & LOAD PASSAGE") {
                    addCustomPassage()
                }
                .buttonStyle(.plain)
                .disabled(charCount == 0)
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundColor(.black)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 6).fill(charCount > 0 ? SkeuoTheme.ledCyan : Color.gray.opacity(0.4)))
            }
        }
        .padding(20)
        .frame(width: 680, height: 440)
        .background(SkeuoTheme.chassisDark)
    }
}

// MARK: - Wrapping Token Layout for Diff Visualization
public struct WrappingHStack: View {
    public let tokens: [DiffToken]

    public var body: some View {
        // Render word tokens with appropriate SSC error highlighting
        FlowLayout(spacing: 6) {
            ForEach(tokens) { tok in
                tokenBadge(tok)
            }
        }
    }

    @ViewBuilder
    private func tokenBadge(_ tok: DiffToken) -> some View {
        switch tok.type {
        case .correct:
            Text(tok.sourceWord ?? "")
                .font(.system(size: 13, weight: .regular, design: .monospaced))
                .foregroundColor(Color(white: 0.85))
                .padding(.horizontal, 4)
                .padding(.vertical, 2)

        case .omission:
            HStack(spacing: 3) {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 9))
                Text(tok.sourceWord ?? "")
                    .strikethrough()
            }
            .font(.system(size: 13, weight: .bold, design: .monospaced))
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.red.opacity(0.85))
            .cornerRadius(4)
            .help("Omission (-1.0): Word was not typed")

        case .substitution:
            VStack(alignment: .leading, spacing: 1) {
                Text(tok.typedWord ?? "")
                    .strikethrough()
                    .foregroundColor(.white)
                if let src = tok.sourceWord {
                    Text(src)
                        .foregroundColor(Color.green)
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                }
            }
            .font(.system(size: 12, weight: .bold, design: .monospaced))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.orange.opacity(0.9))
            .cornerRadius(4)
            .help("Substitution (-1.0): Wrong or misspelled word")

        case .addition:
            HStack(spacing: 3) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 9))
                Text(tok.typedWord ?? "")
            }
            .font(.system(size: 13, weight: .bold, design: .monospaced))
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.purple.opacity(0.85))
            .cornerRadius(4)
            .help("Addition (-1.0): Extra word typed")

        case .halfMistake:
            VStack(alignment: .leading, spacing: 1) {
                Text(tok.typedWord ?? "")
                    .foregroundColor(.black)
                if let src = tok.sourceWord {
                    Text(src)
                        .foregroundColor(Color.blue)
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                }
            }
            .font(.system(size: 12, weight: .bold, design: .monospaced))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.yellow)
            .cornerRadius(4)
            .help("Half Mistake (-0.5): Capitalization or punctuation error")
        }
    }
}

// Simple Flow layout for rendering tokens like a paragraph
public struct FlowLayout: Layout {
    public var spacing: CGFloat = 6

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 700
        var height: CGFloat = 0
        var currentX: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > width {
                height += rowHeight + spacing
                currentX = 0
                rowHeight = 0
            }
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        height += rowHeight
        return CGSize(width: width, height: max(50, height))
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > bounds.maxX {
                currentY += rowHeight + spacing
                currentX = bounds.minX
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: currentX, y: currentY), proposal: .unspecified)
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
