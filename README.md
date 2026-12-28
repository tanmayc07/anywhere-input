# anywhere-input

**Turn speech models already on your Mac into system-wide dictation.**

If you use Orca for voice input, you may already have everything you need. Press **Control–Option–Space** to dictate into a text field in another app. Transcription runs on your Mac without an API key, a server, or a second model download.

## Model reuse today · v0.1.0

- **Orca users** — The app looks for Orca’s English Parakeet model at the path below. Orca can be closed. Keep the cached file available.
- **Other users** — Supply a compatible local model at launch with `ANYWHERE_INPUT_MODEL`. Orca is optional.
- **Read-only access** — The app uses the file in place. It never downloads, copies, modifies, or deletes your models.

```text
~/Library/Application Support/orca/speech-models/parakeet-unified-en-0.6b/parakeet-unified-en-0.6b-Q8_0.gguf
```

Only Orca’s English Parakeet model has been tested. Other models must support speech recognition through `transcribe-cpp` 0.6.0 with 16 kHz streaming and at least 25-second spans. A GGUF file alone doesn’t guarantee compatibility. Filler removal is tuned for English.

## Where we’re headed

The goal is to help people discover compatible speech models they already have, even if they don’t know where another app saved them. Planned work includes checking known model folders such as Handy and Hugging Face caches, explaining compatibility, and letting users choose a model. Additional inference engines could expand support to formats such as whisper.cpp models.

Today, automatic lookup is limited to the Orca path above. The app does not scan your drive.

## Build and run

Tested on an Apple M2 with 8 GB RAM. The current source requires macOS 27.3 or later, matching Apple Command Line Tools, Rust with Cargo, and CMake.

Clone this repository from GitHub, open its folder in Terminal, and run the following commands. The first build needs internet access to fetch dependencies.

```sh
./build.sh
open dist/anywhere-input.app
```

To use another trusted model, quit the app and launch it with the full path to your file. This setting applies to that launch only.

```sh
open --env "ANYWHERE_INPUT_MODEL=$HOME/Models/your-model.gguf" dist/anywhere-input.app
```

## Dictate

The floating microphone starts near the bottom-right corner. Drag it to move it. A red glow and stop symbol mean recording is active. The glow disappears when recording stops.

1. Focus a text field and click the microphone or press **Control–Option–Space**. Allow microphone access when prompted. Speak when the menu bar shows **Recording**.
2. Click the stop symbol or press the shortcut again to finish, or choose **Cancel recording** to discard. Recordings stop automatically after five minutes.
3. Keep the field focused until pasting finishes. If you see **Copy needed**, choose **Copy last transcript** and paste manually.

The app transcribes while you speak using its own build of `transcribe-cpp` 0.6.0. It tries Metal first, falls back to CPU on initialization failure, and unloads the model after 15 idle minutes. You can start recording while it reloads.

## Privacy and security

- **Automatic paste is optional.** In **System Settings → Privacy & Security → System & App Protection Override**, click **+** and select `dist/anywhere-input.app`. Start with specific apps such as TextEdit. [System-wide access](https://support.apple.com/en-us/149699) grants extensive control over your Mac. Rebuilding the locally signed app may require fresh approval.
- **Dictation stays local.** The app keeps the latest completed transcript in memory until replaced or quit. It does not save audio or transcripts to files or logs.
- **Clipboard exposure.** Automatic paste temporarily uses the system clipboard and attempts to restore it after 600 ms. Clipboard history and Universal Clipboard may retain text. Manual copying replaces the clipboard.
- **Compatibility.** Some fields cannot be verified. Focus checks and paste delivery are separate operations, so avoid switching fields while finishing. Test with non-sensitive text first.

See [Testing](TESTING.md) for checks, measurements, and known validation gaps.

## Code map

| Area | Where to start |
| --- | --- |
| macOS startup and controls | [main.swift](macos/main.swift), [MenuBar.swift](macos/MenuBar.swift), [Shortcut.swift](macos/Shortcut.swift) |
| Recording lifecycle and microphone | [Controller.swift](macos/Controller.swift) coordinates each session. [AudioCapture.swift](macos/AudioCapture.swift) converts audio, monitors the device and enforces the time limit. |
| Text delivery | [Destination.swift](macos/Insertion/Destination.swift) watches focus. [ClipboardPaste.swift](macos/Insertion/ClipboardPaste.swift) handles automatic paste and manual copy. |
| Swift and Rust handoff | [Engine.h](macos/Engine.h) defines the calls and callback IDs. [ffi.rs](src/ffi.rs) handles pointers and strings. |
| Local inference | [engine.rs](src/engine.rs) owns the worker and cancellation. [model.rs](src/model.rs) selects the model and initializes the backend. |
| Transcript processing | [streaming.rs](src/streaming.rs) feeds chunks and finalizes spans. [cleanup.rs](src/cleanup.rs) filters fillers. |
| Verification | Rust tests live beside each module. [Checks.swift](tests/Checks.swift) runs with `--check`. See the [security spec](SECURITY_SPEC.md) for pending work. |

## License

[MIT](LICENSE). Speech models are distributed separately under their own licenses.
