# AutoTyper for Mac

An original macOS utility inspired by a friend's [School AutoTyper](https://github.com/danyyttee2323/school-autotyper). This is **not** a copy of that project's source code.

## Features
- Paste text and have it typed into another focused app
- Speed slider (15–180 words/minute)
- Optional typing errors and corrections (0–10%)
- Pauses after punctuation and paragraph breaks
- Five-second start countdown, Escape to pause, Resume, Stop, and Start Over
- Live progress

## Build
Use Xcode Command Line Tools on macOS 13+:
```bash
bash autotyper/build.sh
open dist/AutoTyper.app
```
Or find the **Build AutoTyper for Mac** GitHub Actions workflow and download the **Press Me - AutoTyper** artifact after a successful build.

## Permission
AutoTyper needs macOS Accessibility permission to emit key presses. When prompted, enable the app in System Settings > Privacy & Security > Accessibility. When launching a new downloaded build, macOS may warn because the app is not notarized.

## Usage
1. Open your target document or text box.
2. Open AutoTyper and paste text. Choose speed and typing errors.
3. Click Start; the program returns to your previous app and types after a countdown.
4. Press Escape to pause, then Resume in the app.

Note: Return can send a message in chat apps. Avoid typing private data in an unintended field. Use only where automation is permitted.
