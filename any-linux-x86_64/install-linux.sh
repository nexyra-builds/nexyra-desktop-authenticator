#!/bin/sh
set -eu
package=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
bin_dir="$HOME/.local/bin"
assets_dir="${XDG_DATA_HOME:-$HOME/.local/share}"
if [ "$(id -u)" -eq 0 ]; then echo "Run this as the desktop user." >&2; exit 1; fi
if [ ! -x /usr/bin/keepassxc-cli ] && [ ! -x /usr/local/bin/keepassxc-cli ]; then
    if command -v apt-get >/dev/null 2>&1; then sudo apt-get install keepassxc
    elif command -v dnf >/dev/null 2>&1; then sudo dnf install keepassxc
    elif command -v pacman >/dev/null 2>&1; then sudo pacman -S --needed keepassxc
    elif command -v zypper >/dev/null 2>&1; then sudo zypper install keepassxc
    else echo 'Install the KeePassXC package for this Linux distribution, then rerun the installer.' >&2; exit 1; fi
fi
if [ ! -x /usr/bin/pkcheck ]; then
    echo 'Install polkit and a desktop authentication agent, then rerun setup.' >&2
    exit 1
fi
echo 'Installing the desktop verification policy and optional TPM helper.'
sudo install -D -o root -g root -m 0755 "$package/nexyra-device-key" /usr/libexec/nexyra-device-key
sudo install -D -o root -g root -m 0644 "$package/ai.nexyra.authenticator.policy" /usr/share/polkit-1/actions/ai.nexyra.authenticator.policy
install -d "$bin_dir" "$assets_dir/applications" "$assets_dir/icons/hicolor/256x256/apps"
# Rename atomically so updates also work while the previous executable is in use.
file=$(mktemp "$bin_dir/.nexyra-XXXXXXXX")
trap 'rm -f "$file"' EXIT
install -m 0755 "$package/nexyra-authenticator" "$file"
mv -f "$file" "$bin_dir/nexyra-authenticator"
install -m 0644 "$package/nexyra-icon.png" "$assets_dir/icons/hicolor/256x256/apps/ai.nexyra.Authenticator.png"
# A GUI session may not have ~/.local/bin in PATH. Quote desktop-entry Exec values.
escaped=$(printf '%s' "$bin_dir/nexyra-authenticator" | sed 's/[\\"$`]/\\&/g;s/%/%%/g')
while IFS= read -r line; do
    case "$line" in Exec=*) printf 'Exec="%s"\n' "$escaped";; *) printf '%s\n' "$line";; esac
done < "$package/ai.nexyra.Authenticator.desktop" > "$assets_dir/applications/ai.nexyra.Authenticator.desktop"
if command -v update-desktop-database >/dev/null 2>&1; then update-desktop-database "$assets_dir/applications"; fi
echo 'Installed. Open Nexyra Authenticator from your application menu.'
