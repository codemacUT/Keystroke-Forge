# Keystroke Forge ⌨️⚡

A native macOS typing exam simulator and performance analytics suite built in Swift & SwiftUI, replicating the **TCS iON / SSC CGL DEST** split-screen interface with zero live feedback, post-submission word-level LCS diff scoring, custom passage importing, and longitudinal progress tracking.

---

## 📁 Project Structure

```
Keystroke Forge/
├── Keystroke Forge.app/          # Pre-compiled, ad-hoc signed macOS Application Bundle
├── src/
│   ├── Resources/
│   │   ├── AppIcon.icns          # Custom dark metallic keycap app icon
│   │   ├── Info.plist            # Bundle metadata (com.codemacut.keystrokeforge)
│   │   ├── ssc_passages.json     # Built-in formal ~2,000-char editorial passages
│   │   └── *.wav                 # Mechanical switch audio assets
│   └── Sources/
│       ├── TypingTestView.swift  # Split-pane exam UI, input restrictions & LCS diff engine
│       ├── AnalyticsManager.swift# Persistent JSON history & mistake diagnostics engine
│       ├── AnalyticsView.swift   # KPI cards, WPM/Error% trend charts & session log
│       ├── SkeuoTheme.swift      # Skeuomorphic chassis, metallic bevels & LED indicators
│       ├── SkeuoAudio.swift      # Low-latency CoreAudio feedback engine
│       └── main.swift            # macOS AppDelegate, window setup & ⌘Q support
└── scripts/
    ├── build.sh                  # Native Apple Silicon Swift build & codesign script
    └── run.sh                    # Launch script
```

---

## 🚀 Key Features

### 1. Authentic Split-Pane Exam Simulator
- **Top Pane (Source Passage)**: Read-only, non-selectable, non-copyable passage (~1,950–2,050 characters) with manual vertical scrolling.
- **Bottom Pane (Restricted Input)**: Native AppKit `NSTextView` with spellcheck, autocorrect, grammar checking, smart quotes/dashes, text replacement, and completion disabled.
- **Strict Input Guardrails**: Blocks `Cmd+C/X/V/Z/A`, right-click context menu, `Tab`, and `F1–F12` while keeping `Backspace`, `Delete`, Arrow keys, and `⌘Q` working normally.
- **Flexible Timer & Strict Mode**: Configurable `5` / `10` / `15`-minute countdown with auto-submit at `00:00`, early `SUBMIT TEST`, and `STRICT MODE` (hides live keystroke counter).

### 2. Post-Submission Word-Level LCS Evaluation
- Computes exact SSC Error %:
  `Error % = ((Full Mistakes + 0.5 × Half Mistakes) / Total Source Words) × 100`
- Categorizes **Full Mistakes** (Omissions, Substitutions, Additions) and **Half Mistakes** (Punctuation, Capitalization, Spacing).
- Tracks **Gross WPM**, **Net WPM**, **Key Depressions**, and **Backspace Count**, with a color-coded **Post-Test Diff Highlighter**.

### 3. Analytics & Progress Tracking
- Automatically saves every submitted test to `~/Library/Application Support/Keystroke Forge/typing_history.json`.
- Displays **Net/Gross WPM** and **Error %** trend charts (with a dashed `5.0%` SSC UR cutoff line), trend deltas, mistake-type distribution, primary bottleneck diagnosis, and a full session history log.

### 4. Custom Passage Importer
- Add unlimited practice passages via **`+ ADD`** (paste text or import `.txt`/`.md` files), persisted to `~/Library/Application Support/Keystroke Forge/custom_passages.json`.

---

## 🛠️ Building & Running

### Prerequisites
- macOS 13.0 (Ventura) or later
- Apple Silicon Mac with Xcode Command Line Tools (`swiftc`)

### Build & Launch
```bash
./scripts/build.sh
./scripts/run.sh
```
