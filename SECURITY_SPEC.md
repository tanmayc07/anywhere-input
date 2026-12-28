# anywhere-input security hardening spec

**Baseline** — v0.1.0 source. **Status** — proposed work. The table describes possible failures, not confirmed incidents. Start with S01–S03. Each row can be implemented and tested independently unless noted.

anywhere-input records speech on demand, transcribes locally, and sends Command–V to the app that had focus at stop. It reads Orca’s cached model by default or a compatible file selected with `ANYWHERE_INPUT_MODEL`. Keep both paths working.

| ID | Priority | What could go wrong | Required behavior and acceptance check |
|---|---|---|---|
| S01 | P0 | Words land in a different field or a password box. | In [Destination.swift](macos/Insertion/Destination.swift), share the same eligibility check at capture and immediately before dispatch. Test switching fields within one app, switching away and back, losing focus, and a field becoming secure. Each must skip automatic insertion and show **Copy needed**. |
| S02 | P0 | A newer clipboard item is erased, or an old password gets pasted instead of the transcript. | In [ClipboardPaste.swift](macos/Insertion/ClipboardPaste.swift), check clipboard ownership before writing, dispatching, and restoring. Stop on unexpected changes. Test a new copy at each step, two quick dictations, failed writes, and quit during the 600 ms restore delay. Preserve newer items and restore prior formats when still safe. |
| S03 | P0 | Clipboard history or another device retains dictated text. anywhere-input also reads prior clipboard items. | Document exposure before use. Skip automatic paste when the previous contents cannot be safely saved. Test empty, rich-text, and unreadable clipboards with dummy data. Keep manual copy explicit. See S10 for reducing exposure. |
| S04 | P1 | Broad control lets a compromised app interact with unrelated windows. | Keep per-app access and manual copy usable. Test with no access, TextEdit only, and a second unapproved app. Show the specific reason for denial. Never require system-wide access for recording. |
| S05 | P1 | A cancelled or interrupted recording still gets processed or pasted. | In [Controller.swift](macos/Controller.swift), [AudioCapture.swift](macos/AudioCapture.swift), and [engine.rs](src/engine.rs), test cancellation during cold load, microphone denial, device changes, failure, and quit. Stop capture, discard queued audio, and ignore late results. Verify the five-minute cutoff still finishes normally. |
| S06 | P1 | Private speech remains in memory or leaks into files, logs, or network requests. | Keep only the latest completed result until replacement or quit. Release audio after each session. Use dummy speech to check normal and error paths for content in app logs, files, and outbound traffic. No telemetry or cloud fallback. |
| S07 | P1 | A damaged or replaced model reaches native inference code. | Validate local paths and streaming compatibility. Support checking a trusted SHA-256 digest before loading when one is available. Reject a mismatch without fallback. Test a missing file, wrong digest, incompatible model, and both supported path choices. Never download or modify models. |
| S08 | P1 | A dependency introduces a known security issue. | Keep [Cargo.lock](Cargo.lock) and locked builds. Add automated advisory checks for Rust dependencies and separately review bundled native code such as GGML. Record unresolved findings and affected versions. |
| S09 | P1 | A public repository exposes personal data, credentials, or model files. | Before publishing, inspect the staged files and history to be pushed. Exclude Finder metadata, secrets, signing keys, audio, transcripts, models, and build output. Run a secret scan, review personal identifiers, and publish only the intended branch. |
| S10 | P2 | Temporary clipboard use exposes text even when restoration succeeds. | Evaluate direct insertion into a verified editable selection. Test that the clipboard stays untouched and insertion happens once. Never retry with paste after an uncertain insertion. Preserve manual recovery. |
| S11 | P2 | An unverified binary is distributed or a rebuild loses permissions. | Before public binary distribution, use a stable bundle ID, Developer ID signing, and notarization. Verify the downloaded build on a clean Mac. Keep signing secrets out of pull requests. Document permission renewal for local builds. |
| S12 | P3 | A native inference failure affects a process with broad Mac access. | Evaluate a separate restricted inference process. If adopted, verify it cannot control other apps, receives only the required model and audio, and fails without pasting stale text. |

## Scope and handoff

- **P0** addresses immediate paste risks. **P1** covers privacy and source publication. **P2** covers optional insertion improvements and binary releases. **P3** is a design investigation.
- **Residual risk** — macOS checks focus and clipboard ownership separately from dispatch and restoration. A change can still occur between operations. Document this limitation. A sent key event does not prove insertion.
- **Preserve current behavior** — English dictation, local inference, no transcript history, and explicit manual copying. Shorter transcript retention is optional and needs a product decision. Do not change the default silently.
- **Publication** — review third-party licenses and choose a project license before inviting reuse. Keep model weights out of releases. Explain permissions, clipboard use, and security reporting in the public documentation.
- **Verification** — follow [TESTING.md](TESTING.md). Add regression checks for each implemented row. Use disposable text and private test clipboards. Record pass, fail, or untested by ID, including macOS version and remaining risks. Do not include real transcripts. Avoid overwriting a working signed app during tests.

See [README.md](README.md) for setup and [Apple’s permission guide](https://support.apple.com/en-us/149699) for the scope of system-wide control.
