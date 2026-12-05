# Nexyra Authenticator

Nexyra gives you the rotating sign-in codes that websites and apps ask for after your password. It runs on Windows, macOS, and Linux. You verify with your computer and enter your Nexyra PIN. Your codes work offline.

## Will it work with my account?

Look in the service’s **Security** or **Two-factor authentication** settings. If it offers **Authenticator app** and shows a standard time-based QR code or setup key, you can use Nexyra. Each service gives you its own key. You can keep your personal email, work login, and other accounts together in one private vault.

Some services offer several ways to sign in. Choose the option for a **rotating verification code**. Text messages, push approvals, passkeys, and counter-based codes use other sign-in methods. If you’re setting up an Aktiver workspace, use the authenticator QR code shown during registration.

## Get started

| Your computer | How to install |
| --- | --- |
| Windows (x64) | In `dist/windows`, open `Nexyra-Authenticator-Setup-x64.exe`. After setup, open **Nexyra Authenticator** from Start. |
| macOS | In `dist/macos`, open the `.pkg` that matches your Mac. Choose `arm64` for M1 and later. Open Nexyra from Applications. |
| Ubuntu or Debian (x64) | In `dist/ubuntu`, open the `.deb` with your software installer. Open Nexyra from Applications. |
| Other Linux desktops (x64) | In `dist/any-linux-x86_64`, extract the `.tar.gz` and run the included `install-linux.sh`. Open Nexyra from Applications. |

On first launch, **Standard** is selected. It works without a TPM. Choose **Verify with this computer**, complete the desktop prompt and create a **10–12 digit PIN**. Existing vaults accept their original eight-digit PIN. To pick a new PIN, open **Your codes → Vault → Change vault PIN**.

**Hardware** is optional for a new vault. Nexyra checks for a TPM 2.0 on Windows and Linux, or a Secure Enclave on a supported Mac. It tests the hardware key before saving the vault. Hardware vaults disable clipboard actions. You can still type a code, import a QR image or use the camera. Keep each service’s recovery codes. If the hardware or its security settings change, you may need those codes or a previously exported encrypted backup.

Desktop verification uses Windows Hello, your Mac’s Touch ID or password, or a Linux desktop authentication agent. The Linux package installs a polkit policy and monitors the local logind desktop session. The optional TPM integration also uses systemd-creds.

## Add your first account

1. **On the website**, choose **Authenticator app** in its security settings. Leave the page with the QR code open.
2. **In Nexyra**, choose **Add account**. Drag a PNG or JPEG of the QR code into the window. You can also choose **Scan QR** to use your camera or **Paste QR or link** to paste from the clipboard.
3. **If you have a setup key instead**, choose **Can’t scan the QR code?** on the website. Under **Enter a setup key** in Nexyra, enter the service name, your account name, and the key. Choose **Review account**. The usual settings are 6 digits, 30 seconds, and SHA-1. Change them only if the service gives you different settings.
4. **Finish on the website.** Select **Save account** in Nexyra, copy the current code from **Your codes**, and enter it on the setup page. Once the website accepts it, save any recovery codes it gives you.

The next time you sign in, unlock Nexyra, choose the account, and enter its current code. If the countdown is nearly over, wait for the next code. If fresh codes keep getting rejected, check that you selected the right account and that your computer’s date and time are set automatically.

## How KeePassXC protects your accounts

Each QR code contains a secret setup key. The website keeps a copy, and Nexyra uses its copy and your computer’s clock to calculate the same short-lived code. Treat the QR image and setup key like a password. Someone with either can generate the same codes. [How time-based codes work](https://www.rfc-editor.org/rfc/rfc6238)

Nexyra is the Rust desktop app you interact with. It reads the QR code and generates the codes you see. **KeePassXC works behind the scenes** to secure the file holding your setup keys. When you create a vault, Nexyra makes a new encrypted KeePass database (`.kdbx`) and a random device key. In Standard mode your operating system keeps the device key in its credential store. A hardware vault stores a wrapped key or a reference to the TPM-protected key. Nexyra combines that key with your PIN to open the vault and uses the KeePassXC command-line tool when saving it. You can do all of this from the Nexyra window. [About KeePassXC](https://keepassxc.org/)

Nexyra keeps its window above ordinary app windows so you can enter a code while using another app. On Linux it uses X11 or XWayland for this. A Wayland-only desktop controls stacking through its own window rules. Each code has its own countdown beside **Copy**, based on that service’s refresh period.

Your vault locks four minutes after you unlock it, even while you are using it or another app has focus. Locking the desktop or suspending it also locks the vault. Verify with your computer and enter your PIN again to unlock. Use the footer arrows to go back or forward. To remove an account from this device, open its code, select **Remove**, enter your vault PIN, then choose **Remove from vault**. Keep the service’s recovery codes before removing its authenticator entry.

## Back up before switching computers

In **Your codes → Vault → Export encrypted backup**, choose a new file, verify with your computer, enter your current vault PIN and set a separate backup password of at least 12 characters. Keep that password somewhere you can reach if you lose this computer. This backup is portable and can also be opened in KeePassXC.

On the new computer, install Nexyra, create a vault with a new PIN, and choose **Vault → Restore from backup**. Select the backup, verify with the new computer, and enter the new vault’s PIN and the original backup password. Your accounts will generate the same codes as before. Copying the everyday vault file alone leaves its device key behind.

If you lose access to Nexyra, use your encrypted backup or the recovery codes from each service to regain access.

<details>
<summary>Technical details and building from source</summary>

Nexyra supports standard time-based accounts with 6–8 digits, SHA-1, SHA-256, or SHA-512, and periods of 1–3,600 seconds. It reads these settings from the service’s provisioning link. New vaults use Argon2id key derivation and a 256-bit device key protected according to the mode chosen at enrollment. Windows writes new credential records with local-machine persistence. Linux TPM enrollment seals the device secret against the host key, TPM and PCR 7 under a root-owned record scoped to the user and vault. macOS uses a Secure Enclave private key with a user-presence requirement. Windows hardware enrollment requires the Platform Crypto Provider to accept a non-exportable RSA key and its high-protection UI policy.

Standard primary files are named `nexyra-<UUID>.kdbx`, and hardware primary files are named `nexyra-hw-<UUID>.kdbx`. Existing vaults keep their enrollment mode. The Rust app reads the database and stores each service’s setup link in a protected entry. For a new-format vault, it writes an encrypted temporary database, passes its credentials to the local KeePassXC process over a private pipe, and replaces the previous file after KeePassXC finishes. Older vaults keep their original keyfile format.

| OS | Primary vault folder |
| --- | --- |
| Linux | `$XDG_DATA_HOME/nexyraauthenticator`, usually `~/.local/share/nexyraauthenticator` |
| Windows | `%LOCALAPPDATA%\Nexyra\Nexyra Authenticator\data` |
| macOS | `~/Library/Application Support/ai.Nexyra.Nexyra-Authenticator` |

Windows and macOS packages bundle the KeePassXC engine. Linux installers use the distribution’s KeePassXC package. Local macOS builds use ad-hoc signing. Public distribution through Gatekeeper requires Developer ID signing and notarization.

Use a current stable Rust toolchain, Cargo and the native build tools for your OS. Linux builds require Clang/libclang and V4L2 development headers for camera support, and the installed KeePassXC CLI for vault operations. The Linux GUI uses X11 or Wayland with OpenGL. Windows native builds use the MSVC build tools. Windows packaging needs Python 3.11+ and NSIS. macOS builds use Xcode Command Line Tools.

```sh
cargo test --release --locked
cargo run --release --locked
```

Build a distributable archive using `sh packaging/build.sh` on Linux/macOS or `.\packaging\build.ps1` on Windows. Packages land in `dist/`. The included GitHub Actions workflow builds and tests on each native runner when this folder is the repository root. Windows and macOS packaging fetch verified upstream KeePassXC releases at build time. The installed app works offline. Build outputs and vaults are excluded from version control.

The credential-store integration test is opt-in. Run `cargo test --release --locked -- --ignored` in an isolated desktop/keyring session. It checks separate device keys, restart persistence, recovery, duplicate handling, and PIN throttling. Other tests cover RFC 6238 vectors, QR decoding, lock contention and input validation.

</details>
