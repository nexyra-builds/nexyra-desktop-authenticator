# macOS Apple Silicon offline installer plan

Revised December 5, 2026 for Nexyra **0.2.1**, source revision `cef8203` plus the implementation changes made in this session.
Source root: `/Users/jennab/Desktop/nex/dev-authenticator-codebase`.
Status: local installer built, installed and tested on M2/Sonoma14.4. See `VALIDATION.md` for exact results and untested optional features.

## Scope and acceptance

Deliver a self-contained native arm64 `.pkg` for **M1 and newer Macs running Sonoma 14.0 or later**. Install the complete app in `/Applications/Nexyra Authenticator.app`, including its KeePassXC engine and required third-party libraries. Installation and ordinary use must not fetch software, require Rosetta, or require Rust, Cargo, Homebrew, Swift, a separate Qt installation, or a separate KeePassXC installation.

A working M1/Sonoma baseline provides a reasonable compatibility expectation for newer Apple Silicon hardware. A latest-macOS smoke test is recommended; a separate machine for every chip/OS combination is unnecessary. Record actual test systems separately from expected compatibility. The current machine is **M2 / Sonoma 14.4**: a pass here establishes that combination, not a direct M1 or 14.0 test.

Use baseline Rust target `aarch64-apple-darwin`, without newer-chip-only CPU tuning. The latest stable OS listed by Apple on the review date is macOS Golden Gate **27.2.1**; refresh that check for future releases. Only test OS versions supported by the particular Mac model, with no installer maximum-OS or chip-name allowlist. [Rust macOS targets](https://doc.rust-lang.org/rustc/platform-support/apple-darwin.html), [Apple macOS versions](https://support.apple.com/en-us/109033).

The user clarified that this is a **local installer**. Build and test it with local ad-hoc signing; no Apple developer account, Developer ID certificates or notarization is required for completion of this task. Keep the development filename/status accurate. The existing optional public-distribution signing path may remain available, but it is outside the requested local acceptance criteria.

## Updated codebase findings

Paths are relative to the source root.

| Area | Current behavior and packaging consequence |
| --- | --- |
| Version | `Cargo.toml` and `packaging/Info.plist` both specify **0.2.1**; bundle build version is **3**. Derive release version from Cargo while preserving a monotonic numeric bundle build version. |
| Native macOS code | `build.rs` compiles `src/security/apple.m` with ARC and blocks through `cc`, linking Foundation, AppKit, LocalAuthentication and Security. The arm64 target and 14.0 deployment floor must cover this native object too. These are macOS-provided frameworks. |
| UI and assets | `src/main.rs`, `src/design.rs` and Cargo use `eframe`/`egui` with `glow`/OpenGL and embedded fonts/branding. The window floats above ordinary windows; validate rendering, keyboard focus and native dialogs. |
| Native approval | `src/security/apple.m::nx_verify` evaluates device-owner authentication, with a 90-second timeout. Standard enrollment/unlock now requires macOS verification plus the Nexyra PIN. Touch ID is optional; test the Mac password path on desktops without biometric input. [Apple authentication policy](https://developer.apple.com/documentation/localauthentication/lapolicy/deviceownerauthentication). |
| PINs and modes | `src/vault.rs::pin_ok` requires **10–12 digits** for new/changed PINs and retains existing eight-digit unlock. Standard is the default. Hardware is an explicit new-vault choice, not automatic migration. |
| Secure Enclave | `src/device/mod.rs` and `src/security/apple.m::nx_crypt` implement permanent P-256 keys with user presence, device-only accessibility and ECIES wrapping. Enrollment confirms an unwrap before publishing the vault. Hardware availability and actual signed-app key use require physical-device testing; Standard success alone is insufficient. |
| Credential identity | Ordinary credential service remains `ai.nexyra.authenticator`, indexed by vault UUID. Hardware application tags are `ai.nexyra.authenticator.<UUID>`. Preserve these, Secure Enclave key metadata and the existing user data folder during upgrades. |
| Vault files | Recognizes both `nexyra-<UUID>.kdbx` and `nexyra-hw-<UUID>.kdbx`. A hardware vault must not silently fall back to Standard when a key or native approval is unavailable. |
| Session locking | `src/main.rs::SessionClock` enforces an absolute **four-minute** session, including time asleep. Workspace lock/sleep/wake/session-change notifications revoke approvals and pending operations. This replaces any former inactivity-lock assumption. |
| Clipboard and transfers | Hardware vaults disable copy/paste/cut. Standard retains clipboard import/copy. Backup/restore now require fresh native approval, the current vault PIN and a separate backup password; PIN rotation verifies the staged rekey and locks. |
| Backup validation | `src/backup.rs` bounds regular files to 32 MiB, KDBX4 headers to 64 KiB and KDF work before database parsing. Preserve existing-format recovery and rejection behavior. |
| Required engine | `src/vault.rs::persist` still delegates current-format vault encryption to `src/keepassxc.rs::seal`. QR decoding and TOTP generation remain local; no application HTTP client calls were found. |
| Engine trust | macOS production lookup now verifies the full KeePassXC bundle with Apple code signing, identifier **`org.keepassxc.keepassxc`** and upstream Team ID **`G2S7P7J672`**. A Nexyra re-sign of that bundle will be rejected. The test-only engine override bypasses this lookup/trust check. |
| Engine environment | `seal` uses the engine directory as its working directory, removes loader/Qt/QML overrides, sets a system PATH and limits the process to 30 seconds. Validate bundled libraries without developer environment assistance. |
| Existing packaging | `packaging/build.sh` already creates fresh staging, honors `NEXYRA_DIST_DIR`, embeds the full checksum-pinned KeePassXC 2.8.0 app, and writes `.pkg`/ZIP into `dist/macos`. Reuse this work. |
| Existing signing | Optional `NEXYRA_MAC_IDENTITY`, `NEXYRA_INSTALLER_IDENTITY` and `NEXYRA_NOTARY_PROFILE` already sign, notarize and staple the app/package. Complete and verify this flow rather than claiming it is absent. |
| Existing checks | `.github/workflows/desktop.yml` installs the versioned package, checks installed signatures/architecture and engine identity, runs the installed-engine integration test and Swift window/focus check. Implementation moved it from the former root `workflows/` directory so GitHub Actions can discover it. |
| Repository policy | `.gitignore` no longer excludes `dist/`; README requests committing completed installers with source. The plan is untracked, not ignored. Preserve that policy and the existing Linux/Windows artifacts. |

`docs/hardware-backed-authenticator-plan.md` describes implemented Standard/optional Hardware paths but still reports signed Apple Silicon validation, rollback-resistant counters, automatic migration and the High Assurance designation as pending. Installer work must not promote those unfinished claims into guarantees.

## Implementation sequence

### 1. Build the exact native target

- Dispatch Darwin before the generic host build currently at the beginning of `packaging/build.sh`. Leave Linux and Windows behavior intact.
- Pin the validated compiler to **Rust 1.99.0**, which is installed and usable here; the unrelated default stable proxy is incomplete. Record Cargo, SDK, host OS/CPU and source revision. Do not repair global toolchains unnecessarily.
- Use `MACOSX_DEPLOYMENT_TARGET=14.0`, explicit `--target aarch64-apple-darwin`, release mode and `Cargo.lock` for Rust and Objective-C compilation. Reject conflicting target/CPU settings.
- Stage Cargo's actual explicit-target artifact, respecting its configured target directory. Do not package an old `target/release` executable. Inspect target-specific dependency features; Linux/Windows entries in the lockfile are not macOS runtime dependencies.
- Run existing nonignored release tests. Inspect Mach-O architecture, minimum OS, imports, dylibs and rpaths. A 14.0 load command alone does not prove all imported APIs exist on 14.0; minimum-OS execution remains separate evidence.

### 2. Assemble and verify the complete app

```text
Nexyra Authenticator.app/
  Contents/
    Info.plist
    MacOS/nexyra-authenticator
    Helpers/KeePassXC.app/
      Contents/MacOS/keepassxc-cli
      ...unchanged upstream frameworks, plugins and resources...
    Resources/
      Nexyra.icns
      LICENSE and runtime notices/provenance
```

- Set `LSMinimumSystemVersion=14.0`, retain bundle ID `ai.nexyra.Authenticator`, and keep Cargo version/bundle build metadata consistent.
- Obtain the pinned arm64 KeePassXC 2.8.0 archive at build time, or accept a local archive. Verify its pinned SHA-256 before mounting/copying and confirm its original code identity.
- **Preserve the entire upstream signed KeePassXC bundle unmodified.** Do not prune signed resources, rewrite dylibs, strip its binaries, or re-sign it with Nexyra's identity. If the required upstream signature is invalid, stop rather than weakening the production trust rule.
- Require an arm64 slice and a minimum OS no higher than 14.0 for all executable code, frameworks and plugins. Permit external dependencies only when supplied by macOS; reject Homebrew/MacPorts/build-directory paths. Preserve symlinks and executable permissions.
- Run the exact production KeePassXC code-signing requirement against staged and installed helper bundles. Test the app's actual vault save path as well as direct CLI invocation; do not rely on `NEXYRA_TEST_ENGINE`, which bypasses trust under `cfg(test)`.
- Correct `packaging/runtime-sources.txt`, which still describes only Windows. Include macOS runtime source/version/hash, project LICENSE and applicable bundled notices.

### 3. Configure local signing and native authentication

- Keep the existing signing environment variables. Make release mode fail if credentials are missing; use an explicit development mode for the local ad-hoc package.
- Sign Nexyra's executable/outer app with Developer ID Application, Hardened Runtime and timestamp for a release. Preserve valid upstream helper signatures. `--deep` is useful for verification, not indiscriminate re-signing.
- Add the camera entitlement and preserve `NSCameraUsageDescription`. Touch ID does not itself require a Face ID usage string. [Apple camera entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.device.camera), [Apple biometric usage descriptions](https://developer.apple.com/documentation/localauthentication/logging-a-user-into-your-app-with-face-id-or-touch-id).
- Verify final app identity, designated requirement and Keychain/Secure Enclave access. Do not invent a Secure Enclave entitlement or add sharing/App Sandbox permissions blindly. If the exact Keychain configuration requires a restricted access-group entitlement, authorize it through the correct Developer ID profile. Test actual enrollment and unwrap on physical hardware. [Apple Secure Enclave](https://developer.apple.com/documentation/security/protecting-keys-with-the-secure-enclave), [Apple provisioning profiles](https://developer.apple.com/documentation/technotes/tn3125-inside-code-signing-provisioning-profiles).
- Preserve bundle ID, Team ID and key-access identity across releases. Test ad-hoc-to-signed and signed-to-signed upgrades with synthetic vaults; never regenerate a missing device key as an upgrade workaround.
- Reuse app/package notarization and staple/validate both tickets before final checksums. Public-release processing is optional and is not a local-install blocker. A stapled ticket supports default Gatekeeper assessment offline. [Apple notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).

### 4. Build the installer

- Generate `productbuild` synthesis requirements with `arch=["arm64"]` and `os=["14.0"]`. Inspect the finished Distribution for arm64 eligibility, minimum 14.0 and no maximum; do not rely on defaults that can cause a Rosetta prompt. Preserve these requirements when augmenting custom XML.
- Use a component plist with outer app relocation disabled, whole-app `upgrade` replacement, version checking and strict bundle identity. Ensure nested KeePassXC cannot relocate to or be skipped in favor of a separately installed `/Applications/KeePassXC.app`.
- Retain package identifier `ai.nexyra.Authenticator.pkg`. Embed all payloads locally; no network URLs, Installer plugins, external scripts, dependency installers or root launch of Nexyra.
- Add a matching Distribution `pkg-ref` with `must-close` for `ai.nexyra.Authenticator`. Verify quit/cancel behavior without terminating an active vault operation. [Apple Distribution XML](https://developer.apple.com/library/archive/documentation/DeveloperTools/Reference/DistributionDefinitionRef/Chapters/Distribution_XML_Ref.html).
- Preserve `~/Library/Application Support/ai.Nexyra.Nexyra-Authenticator`, both vault filename formats, ordinary credential records and hardware key references. Do not migrate modes automatically.
- For release, sign the final flat package with Developer ID Installer, notarize and staple it. Inspect the final payload and hash the completed bytes. Keep staging out of published artifacts.

### 5. Test on this Mac and record limitations

Use isolated synthetic vaults/records. Do not manipulate any existing user's real vault or credentials. Engineering tests may use Cargo/Swift; the installed app must not require them.

| Check | Required behavior / evidence |
| --- | --- |
| Compiler/unit tests | Native locked release tests pass, including TOTP, QR, backup bounds, mode/PIN validation, approval binding and the four-minute session clock. |
| Engine integration | Run `packaged_engine_seals_readable_vault` against the installed helper. Separately exercise the production trust predicate and actual save path with no test override. A CLI test alone does not establish GUI/native authentication behavior. |
| Credential-store integration | Individually select `verified_changes_require_current_pin_and_lock_invalidates_pending_writes` and `independent_installations_reopen_backup_and_throttle` in an isolated test context. Their synthetic approvals do not prove native prompts. Do not run the Linux/no-TPM ignored test on macOS. |
| Production startup/window | Finder/Applications launch, visible responsive OpenGL UI, floating window and another app retaining keyboard focus. Run existing `check-window-macos.swift` on the engineering machine too; its direct executable launch does not replace Finder testing. Startup must successfully disable core dumps. |
| Standard workflow | Native approval plus 10–12 digit PIN; create/add/save/quit/reopen/unlock; expected TOTP and clipboard/image/paste/manual import. Test cancel, incorrect PIN, native timeout and password fallback without Touch ID. |
| Hardware workflow | On physical Apple Silicon, select Hardware, confirm real enrollment/wrap/unwrap, restart/unlock, failed/cancelled key access and no silent downgrade. Clipboard must remain disabled while image/camera/manual entry works. Standard success does not establish Hardware success. |
| Session/operation revocation | Four-minute absolute expiry even while active; lock, sleep/wake and user switching invalidate the session and pending approvals/writes. Native distributed lock notification behavior needs attended testing, including in the recommended latest-OS smoke test. |
| Protected actions/recovery | Export/restore require fresh native approval, current vault PIN and independent 12+ character backup password. PIN rotation verifies staged rekey, locks, rejects the old PIN and accepts the new one. Reject malformed/oversized/excessive-KDF backups while preserving valid existing backups. |
| Camera/native dialogs | Actual preview and QR capture, permission grant/denial, no-camera fallback; native authentication and asynchronous file dialogs stay usable with the floating window. |
| Upgrade/repair | Legacy eight-digit and current Standard/Hardware fixtures reopen with original keys. Preserve files/credentials; same-version repair works; a newer installed app is not overwritten by an older package. |
| Package/trust | Inspect final Distribution/component metadata, payload paths, ownership, signatures, helper identity, arm64 slices and minimum OS. Verify app with `codesign --verify --deep --strict`; use `pkgutil --check-signature`, `syspolicy_check distribution` and `stapler validate` where applicable to a release. Record expected failures for development signing explicitly. |
| Offline local flow | Install the locally produced payload and run the app/engine with network operations blocked; verify no runtime acquisition is needed. A separate clean/download-quarantined public-distribution test is optional and outside this local task. |

This host is **M2/Sonoma14.4**. The user approved the local administrator dialog, the `.pkg` installation completed successfully, and its receipt and installed payload were verified. All14native tests passed; network-denied production-engine and installed-GUI checks passed. TouchID/camera/Hardware-mode enrollment remain distinct attended checks; see `VALIDATION.md`.

The preferred compatibility baseline remains physical M1/Sonoma 14, with 14.0 preferred for the exact minimum claim. Latest-macOS smoke testing is recommended; intermediate OS/newer model checks are optional. Treat later systems as expected compatible unless observed testing supports a stronger statement. No exhaustive hardware matrix or Apple public-distribution approval is required.

### 6. CI, documentation and outputs

- Put the current workflow under `.github/workflows/desktop.yml`; root `workflows/desktop.yml` is not a discovered GitHub Actions workflow. Preserve its installed-engine and Swift focus tests and existing Linux/Windows coverage. [GitHub workflow location](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax).
- Make this macOS installer job explicit arm64/Sonoma 14+, pin the validated compiler and update paths for versioned artifacts. Do not require the interactive biometric/Secure Enclave tests to pass unattended on a hosted runner; record attended results separately.
- Update README for the native installer, minimum OS, Standard/Hardware behavior and development-vs-release signing. Keep the existing policy of storing completed distributables with source; do not reintroduce a blanket `dist/` ignore.
- Output under `/Users/jennab/Desktop/nex/dev-authenticator-codebase/dist/macos/`, honoring the existing `NEXYRA_DIST_DIR` override. Preserve existing Windows/Linux artifacts.

```text
dist/macos/
  PLAN.md
  nexyra-authenticator-0.2.1-macos-arm64[-development].pkg
  nexyra-authenticator-0.2.1-macos-arm64[-development].zip
  Nexyra Authenticator...app/       # local review/testing artifact if retained
  SHA256SUMS
  BUILD-MANIFEST.txt
  VALIDATION.md
```

Keep the existing optional root release manifest/GPG signing flow compatible. Always record this build's source revision/dirty changes, compiler/SDK, deployment floor, runtime hash and signer identity, package signing/notarization status, final hashes and exact tests performed. Do not include credentials or user secrets.

## Expected implementation files

`packaging/build.sh` Darwin dispatch; dedicated `packaging/build-macos.sh`; generated/template macOS requirements, Distribution and component metadata; `packaging/macos-entitlements.plist`; `packaging/Info.plist`; `rust-toolchain.toml`; runtime provenance/notices; README; and workflow location/configuration. Only change Rust/Objective-C source if native compilation or meaningful tests expose a necessary issue; retain the existing security contract and engine trust pin.

Building, local installation/testing and necessary packaging fixes are now authorized. This plan replaces the earlier assumptions that signing, installed-package checks and `dist/macos` outputs were absent. The final build/test report must distinguish passed checks from pending administrator interaction, native approvals, M1 testing and signed/notarized offline-release validation.
