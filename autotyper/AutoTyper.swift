import AppKit
import SwiftUI
import ApplicationServices

@MainActor
final class TypingEngine: ObservableObject {
    @Published var text = ""
    @Published var speed = 60.0
    @Published var typoRate = 2.0
    @Published var status = "Ready"
    @Published var fraction = 0.0
    @Published var isRunning = false
    @Published var isPaused = false
    @Published var countdown = 0

    private var task: Task<Void, Never>?
    private var target: NSRunningApplication?
    private var lastExternalApp: NSRunningApplication?
    private var appObserver: NSObjectProtocol?
    private var keyboardMonitor: Any?
    private var currentIndex = 0

    init() {
        appObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil, queue: .main
        ) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier != Bundle.main.bundleIdentifier else { return }
            Task { @MainActor in self?.lastExternalApp = app }
        }
        keyboardMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {
                Task { @MainActor in self?.pause() }
            }
        }
    }

    deinit {
        if let monitor = keyboardMonitor { NSEvent.removeMonitor(monitor) }
        if let observer = appObserver { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        task?.cancel()
    }

    func requestPermission() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
        status = "Allow Accessibility for AutoTyper in System Settings, then try Start again."
    }

    func start() {
        guard !text.isEmpty else { status = "Paste some text first."; return }
        guard AXIsProcessTrusted() else { requestPermission(); return }
        task?.cancel()
        currentIndex = 0
        fraction = 0
        isPaused = false
        isRunning = true
        guard let app = lastExternalApp else {
            status = "Open a target app and click its text field first."
            isRunning = false
            return
        }
        target = app
        task = Task { [weak self] in await self?.run() }
    }

    func pause() {
        guard isRunning, !isPaused else { return }
        isPaused = true
        status = "Paused. Keep the insertion point in place."
        NSApp.activate(ignoringOtherApps: true)
    }

    func resume() {
        guard isRunning, isPaused else { return }
        isPaused = false
        status = "Resuming..."
        task?.cancel()
        task = Task { [weak self] in await self?.run(countdownSeconds: 3) }
    }

    func stop() {
        task?.cancel()
        task = nil
        isRunning = false
        isPaused = false
        countdown = 0
        status = "Stopped."
    }

    private func sleep(_ seconds: Double) async -> Bool {
        guard !Task.isCancelled else { return false }
        do {
            try await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
            return !Task.isCancelled
        } catch { return false }
    }

    private func run(countdownSeconds: Int = 5) async {
        guard let target else { stop(); return }
        for second in stride(from: countdownSeconds, through: 1, by: -1) {
            countdown = second
            status = "Starting in \(second)… Switch to the text field."
            if !(await sleep(1)) { return }
        }
        countdown = 0
        // Return to the previously active application; never choose another target silently.
        target.activate(options: [.activateIgnoringOtherApps])
        NSApp.hide(nil)
        if !(await sleep(0.4)) { return }
        let chars = Array(text)
        while currentIndex < chars.count {
            if Task.isCancelled { return }
            if isPaused { return }
            let char = chars[currentIndex]
            let isNewline = char == "\n"
            if char == "\r" {
                currentIndex += 1
                continue
            }
            if !isNewline && char.isASCII && char.isLetter && Double.random(in: 0..<100) < typoRate {
                let wrong: Character = char.isUppercase ? "X" : "x"
                if wrong != char {
                    type(wrong)
                    if !(await sleep(0.08)) { return }
                    key(51) // Backspace
                }
            }
            if isNewline { key(36) } else { type(char) }
            currentIndex += 1
            fraction = Double(currentIndex) / Double(chars.count)
            let base = 60.0 / max(10, speed) / 5.0
            var delay = base * Double.random(in: 0.7...1.35)
            if ".,!?:;".contains(char) { delay += Double.random(in: 0.12...0.33) }
            if char == " " { delay += Double.random(in: 0.03...0.12) }
            if isNewline { delay += Double.random(in: 0.35...0.8) }
            if !(await sleep(delay)) { return }
        }
        isRunning = false
        status = "Done. All characters entered."
        NSApp.activate(ignoringOtherApps: true)
    }

    private func key(_ code: CGKeyCode) {
        guard let down = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: false) else { return }
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    private func type(_ char: Character) {
        var units = Array(String(char).utf16)
        guard !units.isEmpty else { return }
        guard let down = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false) else { return }
        down.keyboardSetUnicodeString(stringLength: units.count, unicodeString: &units)
        up.keyboardSetUnicodeString(stringLength: units.count, unicodeString: &units)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }
}

struct AutoTyperView: View {
    @StateObject private var engine = TypingEngine()
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("AutoTyper").font(.largeTitle).bold()
                    Text("Type text into another Mac app, one character at a time.")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "keyboard").font(.largeTitle).foregroundStyle(.tint)
            }
            TextEditor(text: $engine.text)
                .font(.system(size: 15, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(.quaternary.opacity(0.4))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .frame(minHeight: 220)
            HStack {
                Text("Speed")
                Slider(value: $engine.speed, in: 15...180, step: 5)
                Text("\(Int(engine.speed)) WPM").monospacedDigit().frame(width: 75)
            }
            HStack {
                Text("Typos")
                Slider(value: $engine.typoRate, in: 0...10, step: 1)
                Text("\(Int(engine.typoRate))%").monospacedDigit().frame(width: 75)
            }
            HStack(spacing: 12) {
                Button("Start (⌘↩)") { engine.start() }
                    .keyboardShortcut(.return, modifiers: [.command])
                    .buttonStyle(.borderedProminent)
                    .disabled(engine.isRunning)
                Button("Pause") { engine.pause() }.disabled(!engine.isRunning || engine.isPaused)
                Button("Resume") { engine.resume() }.disabled(!engine.isPaused)
                Button("Start Over") { engine.stop(); engine.start() }
                    .disabled(engine.text.isEmpty)
                Button("Stop") { engine.stop() }.disabled(!engine.isRunning)
                Spacer()
            }
            ProgressView(value: engine.fraction)
            Text(engine.status).foregroundStyle(.secondary)
            Text("Click your target text field before using Start. The app counts down for 5 seconds. Press Esc to pause. Line breaks act as Return, which may send messages in chat apps.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(minWidth: 670, minHeight: 560)
    }
}

@main
struct AutoTyperApp: App {
    var body: some Scene {
        WindowGroup { AutoTyperView() }
    }
}
