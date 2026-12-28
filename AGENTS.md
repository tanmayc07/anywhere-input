# Working on anywhere-input

Native macOS menu-bar dictation with a Swift front end and a Rust inference engine. Start with the project map in README.md.

## Where changes belong

- Keep keyboard handling in macos/Shortcut.swift, UI in MenuBar.swift, session transitions in Controller.swift, and microphone work in AudioCapture.swift.
- Keep focus validation and clipboard operations in macos/Insertion/. Keep model selection, streaming and transcript cleanup in their respective src/ modules.
- Update macos/Engine.h and src/ffi.rs together for changes across the language boundary. Run inference off the main thread.

## Privacy and safety

- Use local models read-only. Never download or commit weights, recordings, transcripts, signing material or build outputs.
- Never log speech, typed text or clipboard contents. Inspect only the input needed for the shortcut.
- Preserve cancellation, focus checks and clipboard change checks. If the destination is uncertain, leave manual copying available.
- Keep permission requests specific and document changes in README.md. See SECURITY_SPEC.md for open risks.

## Verification

- Run ./build.sh on macOS to build, locally sign and run the Swift checks in tests/Checks.swift.
- For Rust changes run cargo fmt --check and cargo test --release --locked. See TESTING.md for optional model-dependent tests.
- Add a regression check for behavior changes. Use disposable text for live checks and report anything untested. Rebuilding can require renewed macOS permissions.
- Keep commits scoped to the task. Check git status and git diff before committing. Push only the requested branch.
