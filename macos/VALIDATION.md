# Local macOS validation — Nexyra 0.2.1

Test date: December 5, 2026. Local installation only; Apple public-distribution processing is outside this task.

## Build and package

- Test host: Apple M2, Mac14,2; macOS Sonoma 14.4 (23E214).
- Native Rust/Cargo 1.99.0, SDK 14.4, explicit `aarch64-apple-darwin`, `MACOSX_DEPLOYMENT_TARGET=14.0`.
- Source baseline: `cef8203f33588ec2c7436a2ca6febe99d05ca8aaddcdb43d5b678551fe22fa49`, plus local packaging/docs/test-fixture changes.
- Rust/Objective-C product source required no fixes. The Objective-C bridge compiled successfully with the 14.0 floor.
- Self-contained package: `nexyra-authenticator-0.2.1-macos-arm64-development.pkg` (55,408,773 bytes).
- Package SHA-256: `8a90b726843216184e61a8629a97a7b426977de22b533340a51a2822a4852979`.
- ZIP SHA-256: `dfd03f51813b8b819e9453cd83024a5616927eb71d8cd9478b902f3c37a14a7d`.
- Bundle version 3; minimum macOS 14.0; native execution; no Intel/Rosetta payload requirement.
- App is locally ad-hoc signed. Installer is a local unsigned package; no Apple account or notarization was used.

## Passed checks

| Check | Result |
| --- | --- |
| Native release tests | **11 passed**, 0 failed; three ignored integrations subsequently selected individually. |
| Packaged engine integration | **Passed** `packaged_engine_seals_readable_vault`, 1.88 s. |
| Approval/PIN/rekey/write invalidation | **Passed** `verified_changes_require_current_pin_and_lock_invalidates_pending_writes`, 2.17 s. |
| Persistence/backup/restore/throttling | **Passed** `independent_installations_reopen_backup_and_throttle`, 3.30 s. |
| Total native tests | **All 14 passed** across the regular and selective integration runs. Synthetic UUID Keychain records were cleaned by successful tests. |
| Upstream runtime input | Pinned KeePassXC 2.8.0 arm64 DMG SHA-256 verified before mounting/copying. |
| Complete bundle architecture/dependencies | **57 Mach-O files checked** for arm64, compatible macOS minimum and bundled/system-only dependencies. Rust executable minOS14.0, SDK14.4. |
| App and engine signatures | App verifies with `codesign --verify --deep --strict`. Bundled helper retains required upstream identifier `org.keepassxc.keepassxc`, Team `G2S7P7J672`. |
| Actual production engine lookup | **Passed** original `src/keepassxc.rs` compiled with `cfg(test)=false`, launched from copied bundle layout, cwd `/`, no test override; networking and reads of standalone `/Applications/KeePassXC.app` denied. Synthetic vault resealed; new password accepted, old password rejected. |
| Installer metadata/payload | `productbuild` accepts arm64-only, minimum14.0/no maximum, embedded local component. Fixed application destination, whole-app replacement, version checks and must-close metadata verified. `installer -showChoicesXML` recognizes the package. |
| Extracted-payload installation | Verified final package expanded and its signed app copied into `/Applications/Nexyra Authenticator.app`; installed signatures pass. |
| Native GUI rendering/stacking/focus | **Passed** installed-app Swift check with AppKit event dispatch, network operations denied and temporary app-data home. Nexyra at layer3 remained above peer; peer remained active/key. User also confirmed focus works. |
| Configuration checks | Shell syntax, plist lint, workflow YAML parsing and `git diff --check` passed. |

The initial focus-check failure was a test-fixture defect: it pumped Foundation's run loop without dispatching AppKit events. The corrected fixture waits for focus to settle, then requires stable focus/stacking for two seconds. The application itself needed no focus change.

## Installation receipt

**Passed.** The user approved the macOS administrator dialog and `/usr/sbin/installer` returned exit0 with `The install was successful.`

Receipt: `ai.nexyra.Authenticator.pkg`, version `0.2.1`, volume `/`, location `Applications`. Post-install app and upstream-helper signature verification and arm64 checks passed; installed metadata reports version0.2.1 and minimum14.0. The installed app was then opened through LaunchServices and its running process confirmed.

The privileged Installer context could not use the initial Desktop path. A byte-identical SHA-256-verified copy under `/private/tmp` installed successfully. The deliverable in `dist/macos` is unchanged.

## Scope of the evidence

- This is an actual M2/Sonoma14.4 test, not a direct M1, 14.0 or newest-macOS test. The binary targets baseline arm64 and14.0; compatibility with other supported Apple Silicon Macs is expected.
- Integration tests use synthetic approvals. They validate vault/Keychain behavior but do not establish interactive Touch ID/password approval, camera capture, sleep/session-switch behavior or every UI action.
- Secure Enclave's standalone local probe returned `errSecMissingEntitlement` (-34018), while native device-owner authentication was available. Hardware-mode enrollment was not certified; Standard mode is the default. No attempt was made to weaken the hardware-vault policy or invent entitlements.
- Network-denied engine and GUI tests establish local offline runtime behavior. Download-quarantine/public-distribution certification is outside the user's local-install scope.

Additional test harnesses were temporary under `/tmp/nexyra-production-engine-f8umlead` and `/tmp/nexyra-hardware-preflight.sb0EF3`. No real user vault or account secrets were used.
