# v1.3.45 release closure

Gameplay is frozen at test.8 (`cce454e0c029bc375ac4ea14eccda10326112370`).
This release changes version identifiers and release/upgrade verification only.

Cumulative player changes since v1.3.44:
- Find deferred chapter reward equipment without automatic equipping.
- See material uses from currently unlocked recipes.
- Browse other alchemy recipes without changing the active furnace.
- Keep book controls stable while live resources and search progress change.
- Distinguish selecting a saved journey from actually resuming it.
- Explain recorded trial equipment before comparing attempts.
- Reach manual cultivation from realm-gated chapter navigation.
- Explain mutually exclusive opportunity rewards before choosing.

## Upgrade evidence boundary

Legacy `qa_v1345_compat.py` is an empty-data activation smoke test, not proof of
progress preservation or independent restart. The progress harness mounts exact
public Windows embedded packs / macOS PCKs under an unmodified official Linux
export template. It uses production bootstrap, release panel, policy, staging,
snapshot and rollback code. X11 keyboard input drives the manual menu actions.
Only platform selection and transport responses are test adapters; local byte
responses do not exercise HTTPRequest, redirects, or native installation.
Before publication the release metadata is a fixture; after publication the
actual metadata and anonymously downloaded bytes must be checked again.

Full test.8 installations and v1.3.44 launchers with test.8 mounted are distinct
installation identities. Each receipt must state the built-in and active version.
A saved paused legal progress fixture avoids offline-resource noise. Compare
claimed rewards, pending opportunity, equipped items, inventory and resources;
record process IDs, independent second boot, manual rollback and failure recovery.
Never infer these checks from version metadata alone.

## Source archive

Retain independent Git-tree/blob verification of every tracked Python test and
its original bytes, including continuous_capture_audit_test.py and its analyzer.
Missing or modified files must fail. Run the audit from a fresh archive extraction.
Previously published test.7 files remain unchanged.

## Retained limitations

Two historical sword pacing assertions remain unchanged; they are not newly
introduced failures or waived tests. Linux headless/X11 software rendering and
payload tests do not establish Windows/macOS native GUI, installation, audio,
physical GPU transparency, multi-monitor or long-duration stability. Those native
checks remain deferred. Windows packages lack publisher signing; macOS uses
ad-hoc signing and is not notarized.

## Reproduce isolated progress runs

`tools/qa_v1345_progress.py CANDIDATE NEW_WORKSPACE` requires `--base44-dir`,
`--test8-dir`, `--test8-release`, `--save`, and `--template`. Supply the verified
public archive directories, actual test.8 release JSON, a legitimate paused save,
and the pinned official Linux debug export template. An isolated X11 display
(default `:91`) plus existing libX11/libXtst supplies real keyboard events.
Use `--public-release` only for captured actual target release metadata.

Every workspace is new. The driver reaps automatic-restart descendants and checks
exit codes and logs. `QA_DIAGNOSTIC=1` permits collection to continue after an
exit-resource diagnostic, but retains `passed=false` and a separate receipt;
it never turns that diagnostic into a passed test. Default strict runs stop.
`QA_MODES` and `QA_PLATFORMS` select explicit cases and are recorded in results.
The default modes include old44, full test8, an old44 launcher with test8 mounted,
fresh full final package with a progress save, empty-data new installation, corrupt download and failed-start recovery. The mounted
prior-test8 pointer is a fixture unless its preparation is separately witnessed.

## Measured exit diagnostic retained

The old public v1.3.44 -> old public test.8 manual update/rollback baseline
reproduced the same Linux export-template exit diagnostic seen in the candidate:
AudioStreamPlaybackWAV and AudioStreamWAV, each reference count 1, associated with
`res://assets/audio/music.wav`. Functional progress/restart/recovery assertions
and process exit codes are reported separately from this failed strict teardown
check. The root cause and native audio impact are not established; it is not fixed.
The diagnostic collector accepts no extra object, reference, resource or error;
its negative tests preserve strict failure by default. This does not relabel the
exit diagnostic as a pass.

Parent teardown output can interleave with the restarted child banner. Diagnostic
blocks are therefore bounded by ObjectDB warning starts, with exact object and
resource counts; shared-log PID attribution is deliberately left unknown.
