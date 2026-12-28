#!/usr/bin/env bash
# INSTALL-LINUX-v5.8.1.sh
# Double-click to run the interactive menu.
# Linux installers (.deb, .rpm, .tar.gz, .snap) are downloaded from the GitHub release.
#
# Usage:
#   chmod +x "INSTALL-LINUX-v5.8.1.sh"
#   ./ "INSTALL-LINUX-v5.8.1.sh"          (interactive menu)
#   ./ "INSTALL-LINUX-v5.8.1.sh" --uninstall

set -euo pipefail

REPO="Zirren-Git/CalendarFlow"
API_BASE="https://api.github.com/repos/$REPO"
TAG="v5.8.1"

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
        ;;
    arm64)
        DEB_NAME="linwood-flow-linux-arm64.deb"
        TAR_NAME="linwood-flow-linux-arm64.tar.gz"
        SNAP_NAME="flux_5.3.0_arm64.snap"
        ;;
    *)
        write_error "Unsupported architecture: $ARCH"
        exit 1
        ;;
esac

# ---- If no arguments, show interactive menu ----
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

# ---- Parse arguments ----
UNINSTALL=0
INSTALLER_PATH=""
LAUNCH_AFTER="y"
INSTALL_DIR=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --uninstall) UNINSTALL=1; shift ;;
        --no-prompt) NOPROMPT=1; shift ;;
        --installer) INSTALLER_PATH="$2"; shift 2 ;;
        --arch) ARCH_OVERRIDE="$2"; shift 2 ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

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

# ---- Download installer ----
case "$ARCH" in
    x86_64)
        PKG_NAME="linwood-flow-linux-x86_64.deb"
        ;;
    arm64)
        PKG_NAME="linwood-flow-linux-arm64.deb"
        ;;
esac

ASSET_URL="https://github.com/$REPO/releases/download/$TAG/$PKG_NAME"
TEMP_DIR=$(mktemp -d)
PKG_PATH="$TEMP_DIR/$PKG_NAME"

echo "Downloading $PKG_NAME..."
curl -sL -H "Accept: application/octet-stream" -o "$PKG_PATH" "$ASSET_URL"

SIZE=$(stat -c%s "$PKG_PATH" 2>/dev/null || stat -f%z "$PKG_PATH")
SIZE_MB=$((SIZE / 1048576))
write_success "Downloaded ${SIZE_MB} MB"
echo ""

# ---- Prompt for settings ----
INSTALL_METHOD="deb"

if [[ -z "${NOPROMPT:-}" ]]; then
    echo "Installation settings:"
    read -rp "  Launch Flow after install? [y/n] (default: y): " LAUNCH_AFTER
    LAUNCH_AFTER="${LAUNCH_AFTER:-y}"
    echo ""
fi

# ---- Install ----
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

echo ""
write_success "Flow installed successfully!"
echo ""
echo "  You can now start Flow from your application menu or run: flow"
echo ""

if [[ "$LAUNCH_AFTER" == "y" || "$LAUNCH_AFTER" == "Y" ]]; then
    write_info "Launching Flow..."
    if command -v flow >/dev/null 2>&1; then
        flow &
    else
        write_warn "flow executable not found to launch automatically."
    fi
fi

# Cleanup
rm -rf "$TEMP_DIR"
