#!/usr/bin/env bash
# INSTALL LINUX.sh
# Unified Linux installer for Flow.
# Auto-detects architecture, downloads the correct package from GitHub releases,
# installs or uninstalls it with your chosen settings.
#
# Usage:
#   chmod +x "INSTALL LINUX.sh"
#   ./ "INSTALL LINUX.sh"          (interactive menu)
#   ./ "INSTALL LINUX.sh" --uninstall
#
# Everything is interactive. All defaults are safe.

set -euo pipefail

REPO="Zirren-Git/CalendarFlow"
API_BASE="https://api.github.com/repos/$REPO"
# Linux installers (.deb, .rpm, .tar.gz, .snap) live in a separate release tagged v5.8.1-installers.
# Scripts + APKs live in v5.8.1.
INSTALLER_TAG="v5.8.1-installers"

UNINSTALL=0
NOPROMPT=0
VERSION=""
ARCH_OVERRIDE=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --uninstall) UNINSTALL=1; shift ;;
        --no-prompt) NOPROMPT=1; shift ;;
        --version) VERSION="$2"; shift 2 ;;
        --arch) ARCH_OVERRIDE="$2"; shift 2 ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

write_banner() {
    echo ""
    echo "╔════════════════════════════════════════════╗"
    echo "║          Flow - Linux Installer          ║"
    echo "╚════════════════════════════════════════════╝"
    echo ""
}

write_success() { echo "  [OK] $1" ; }
write_info()  { echo "  > $1" ; }
write_warn()  { echo "  [!] $1" ; }
write_error() { echo "  [X] $1" ; }

# ---- Detect architecture ----
detect_arch() {
    local arch
    arch="$(uname -m)"
    case "$arch" in
        x86_64|amd64) echo "x86_64" ;;
        aarch64|arm64) echo "arm64" ;;
        *) echo "unknown" ;;
    esac
}

ARCH="${ARCH_OVERRIDE:-$(detect_arch)}"

write_banner
write_info "Architecture: $ARCH"

case "$ARCH" in
    x86_64)
        DEB_NAME="linwood-flow-linux-x86_64.deb"
        TAR_NAME="linwood-flow-linux-x86_64.tar.gz"
        SNAP_NAME="flux_5.3.0_amd64.snap"
        RPM_NAME=""
        ;;
    arm64)
        DEB_NAME="linwood-flow-linux-arm64.deb"
        TAR_NAME="linwood-flow-linux-arm64.tar.gz"
        SNAP_NAME="flux_5.3.0_arm64.snap"
        RPM_NAME=""
        ;;
    *)
        write_error "Unsupported architecture: $ARCH"
        exit 1
        ;;
esac

# ---- If no arguments at all, show interactive menu ----
if [[ $# -eq 0 ]]; then
    echo "What would you like to do?"
    echo "  1) Install Flow"
    echo "  2) Uninstall Flow"
    echo "  3) Exit"
    echo ""
    read -rp "  Select an option (1-3): " choice
    echo ""
    case "$choice" in
        1) ;;
        2) UNINSTALL=1 ;;
        *) write_info "Goodbye!"; exit 0 ;;
    esac
fi

# ---- Resolve version ----
if [[ -z "$VERSION" ]]; then
    if [[ "$UNINSTALL" -eq 1 ]]; then
        VERSION="v5.8.1"  # version not needed for uninstall
    else
        write_error "You must specify a version to install. Use --version v5.8.1."
        exit 1
    fi
fi

if [[ "$UNINSTALL" -eq 0 ]]; then
    write_info "Resolving version $VERSION from installer release ($INSTALLER_TAG)..."
    RELEASE_JSON=$(curl -s -H "Accept: application/vnd.github+json" "$API_BASE/releases/tags/$INSTALLER_TAG")
fi

# ---- Uninstall mode ----
if [[ "$UNINSTALL" -eq 1 ]]; then
    write_info "Uninstall mode enabled."
    if command -v apt-get >/dev/null 2>&1; then
        if dpkg -l | grep -q '^ii  flow '; then
            write_info "Removing flow via apt..."
            sudo apt-get remove -y flow
            write_success "Flow uninstalled."
        else
            write_warn "Flow is not installed via apt."
        fi
    elif command -v rpm >/dev/null 2>&1; then
        if rpm -qa | grep -qi '^flow'; then
            write_info "Removing flow via rpm..."
            sudo rpm -e flow
            write_success "Flow uninstalled."
        else
            write_warn "Flow is not installed via rpm."
        fi
    elif command -v snap >/dev/null 2>&1; then
        if snap list 2>/dev/null | grep -qi '^flow'; then
            write_info "Removing flow via snap..."
            sudo snap remove flow
            write_success "Flow uninstalled."
        else
            write_warn "Flow is not installed via snap."
        fi
    else
        write_error "No package manager found for uninstall."
        exit 1
    fi
    exit 0
fi

# ---- Prompt for settings ----
INSTALL_METHOD="deb"
INSTALL_DIR=""
LAUNCH_AFTER="y"

if [[ "$NOPROMPT" -eq 0 ]]; then
    echo "Installation settings:"
    read -rp "  Install method (deb/rpm/snap/tar) [deb]: " INSTALL_METHOD
    INSTALL_METHOD="${INSTALL_METHOD:-deb}"
    read -rp "  Install directory [(default)]: " INSTALL_DIR
    read -rp "  Launch Flow after install? [y/n] (default: y): " LAUNCH_AFTER
    LAUNCH_AFTER="${LAUNCH_AFTER:-y}"
    echo ""
fi

# ---- Determine package ----
case "$INSTALL_METHOD" in
    deb)   PKG_NAME="$DEB_NAME" ;;
    rpm)   PKG_NAME="$RPM_NAME" ;;
    snap)  PKG_NAME="$SNAP_NAME" ;;
    tar)   PKG_NAME="$TAR_NAME" ;;
    *)
        write_error "Unknown install method: $INSTALL_METHOD"
        exit 1
        ;;
esac

if [[ -z "$PKG_NAME" ]]; then
    write_error "Package not available for $ARCH with method $INSTALL_METHOD."
    exit 1
fi

ASSET_URL="https://github.com/$REPO/releases/download/$INSTALLER_TAG/$PKG_NAME"
TEMP_DIR=$(mktemp -d)
PKG_PATH="$TEMP_DIR/$PKG_NAME"

echo "Downloading $PKG_NAME..."
curl -sL -H "Accept: application/octet-stream" -o "$PKG_PATH" "$ASSET_URL"

SIZE=$(stat -c%s "$PKG_PATH" 2>/dev/null || stat -f%z "$PKG_PATH")
SIZE_MB=$((SIZE / 1048576))
write_success "Downloaded ${SIZE_MB} MB"
echo ""

# ---- Install ----
case "$INSTALL_METHOD" in
    deb)
        write_info "Installing .deb package..."
        if command -v apt-get >/dev/null 2>&1; then
            sudo apt-get update -qq
            sudo apt-get install -y "$PKG_PATH"
        elif command -v dpkg >/dev/null 2>&1; then
            sudo dpkg -i "$PKG_PATH"
            sudo apt-get install -f -y
        else
            write_error "Neither apt-get nor dpkg found."
            exit 1
        fi
        ;;
    rpm)
        write_info "Installing .rpm package..."
        if command -v dnf >/dev/null 2>&1; then
            sudo dnf install -y "$PKG_PATH"
        elif command -v yum >/dev/null 2>&1; then
            sudo yum install -y "$PKG_PATH"
        elif command -v rpm >/dev/null 2>&1; then
            sudo rpm -i "$PKG_PATH"
        else
            write_error "No RPM package manager found."
            exit 1
        fi
        ;;
    snap)
        write_info "Installing .snap package..."
        if command -v snap >/dev/null 2>&1; then
            sudo snap install "$PKG_PATH"
        else
            write_error "snap not found."
            exit 1
        fi
        ;;
    tar)
        write_info "Extracting .tar.gz package..."
        TAR_DEST="${INSTALL_DIR:-$HOME/.local/share/flow}"
        mkdir -p "$TAR_DEST"
        tar -xzf "$PKG_PATH" -C "$TAR_DEST"
        write_success "Extracted to $TAR_DEST"
        ;;
esac

echo ""
write_success "Flow installed successfully!"
echo ""
echo "  You can now start Flow from your application menu or run: flow"
echo ""

if [[ "$LAUNCH_AFTER" == "y" || "$LAUNCH_AFTER" == "Y" ]]; then
    write_info "Launching Flow..."
    if command -v flow >/dev/null 2>&1; then
        flow &
    elif [[ -n "${TAR_DEST:-}" && -x "$TAR_DEST/flow" ]]; then
        "$TAR_DEST/flow" &
    elif [[ -n "${TAR_DEST:-}" && -x "$TAR_DEST/release/bundle/flow" ]]; then
        "$TAR_DEST/release/bundle/flow" &
    else
        write_warn "flow executable not found to launch automatically."
    fi
fi

# Cleanup
rm -rf "$TEMP_DIR"
