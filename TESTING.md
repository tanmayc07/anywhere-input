# anywhere-input checks

```sh
cargo test --release
cargo test --release -- --ignored --test-threads=1 --nocapture
dist/anywhere-input.app/Contents/MacOS/anywhere-input --check
```

The ignored tests require the existing model. They check recording IDs across the C interface after cancellation, an accelerated idle timeout, queued partial audio, cancellation and paced 10- and 30-second tones. The bundle check uses a private pasteboard. The pause threshold is four consecutive 100 ms chunks below 0.005 RMS after 20 seconds of audio. Continuous spans end at 25 seconds.

Drag the floating microphone without starting capture. Check it across Spaces and full-screen windows. Start by click and stop by shortcut, then reverse. Verify the glow ends on stop or cancel and the text field retains focus.

For live checks use disposable fields in TextEdit and a browser. Dictate for 10 and 30 seconds, verify insertion once without submission, note menu timing, and check the previous clipboard. Repeat while switching fields immediately after stop and verify manual recovery. Deny microphone access, then re-enable it. Disconnect an external default input during recording and check for an interruption error. Use `vmmap -summary $(pgrep -x anywhere-input)` during and after a session to compare process footprints.

## Local validation on the M2

Browser and native editor paste were tested on an earlier build. Retest microphone denial and disconnection after changes to device monitoring.

| Measurement | Observed |
| --- | --- |
| First model load and warmup on Metal | 8.02 s |
| Repeat fresh process with warm caches | 1.62 s |
| Warm idle app physical footprint | 92–131 MiB |
| Native harness peak physical footprint during a 30 s tone run | 131 MiB |
| Engine stop to final text, 10 s tone | 183–190 ms |
| Engine stop to final text, 30 s tone | 138–1,641 ms |

The native harness fed samples directly through the app’s Rust interface and finished in about 197 ms on its last run. The memory figures use macOS physical footprint accounting, which can exclude reclaimable pages of the mapped 698 MiB model. Real microphone peak memory and end-to-end paste latency were not isolated. The sub-second goal remains unverified. The selected backend was Metal (MTL0). CPU fallback was not forced.
