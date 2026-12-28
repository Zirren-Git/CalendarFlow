#!/usr/bin/env bash
# INSTALL LINUX.sh
# Unified Linux installer for Flow.
#
# Linux installers (.deb, .rpm, .tar.gz, .snap) are NOT in the GitHub release
# — they are built locally or from CI. This script helps you run a locally
# built installer.
#
# Usage:
#   chmod +x "INSTALL LINUX.sh"
#   ./ "INSTALL LINUX.sh"          (interactive menu)
#   ./ "INSTALL LINUX.sh" --uninstall
#   ./ "INSTALL LINUX.sh" --installer /path/to/linwood-flow-linux-x86_64.deb
#
# Everything is interactive. All defaults are safe.

set -euo pipefail

UNINSTALL=0
NOPROMPT=0
INSTALLER_PATH=""
ARCH_OVERRIDE=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --uninstall) UNINSTALL=1; shift ;;
        --no-prompt) NOPROMPT=1; shift ;;
        --installer) INSTALLER_PATH="$2"; shift 2 ;;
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

# ---- Find installer ----
if [[ -z "$INSTALLER_PATH" ]]; then
    # Look for a locally built installer
    candidates=(
        "$HOME/Downloads/linwood-flow-linux-${ARCH}.deb"
        "$HOME/Downloads/linwood-flow-linux-${ARCH}.tar.gz"
        "$HOME/Downloads/flux_5.3.0_$( [[ "$ARCH" == "x86_64" ]] && echo amd64 || echo arm64 ).snap"
        "$HOME/.local/share/flow/linwood-flow-linux-${ARCH}.deb"
        "$HOME/.local/share/flow/linwood-flow-linux-${ARCH}.tar.gz"
        "$HOME/flow/build/linux/x64/linwood-flow-linux-x86_64.deb"
        "$HOME/flow/build/linux/arm64/linwood-flow-linux-arm64.deb"
        "$HOME/flow/build/linux/x64/linwood-flow-linux-x86_64.tar.gz"
        "$HOME/flow/build/linux/arm64/linwood-flow-linux-arm64.tar.gz"
    )
    INSTALLER_PATH=""
    for c in "${candidates[@]}"; do
        if [[ -f "$c" ]]; then INSTALLER_PATH="$c"; break; fi
    done
    if [[ -z "$INSTALLER_PATH" ]]; then
        write_error "No installer found."
        write_info "Build it locally (see LOCAL_BUILD_RULES.md) or download from CI artifacts."
        write_info "Then pass the path: ./"\''INSTALL LINUX.sh'\'' --installer /path/to/linwood-flow-linux-x86_64.deb"
        exit 1
    fi
fi

if [[ ! -f "$INSTALLER_PATH" ]]; then
    write_error "Installer not found: $INSTALLER_PATH"
    exit 1
fi

write_info "Using installer: $INSTALLER_PATH"

# Determine method from extension
case "$INSTALLER_PATH" in
    *.deb)   INSTALL_METHOD="deb" ;;
    *.rpm)   INSTALL_METHOD="rpm" ;;
    *.snap)  INSTALL_METHOD="snap" ;;
    *.tar.gz|*.tgz) INSTALL_METHOD="tar" ;;
    *)
        write_error "Unknown installer type: $INSTALLER_PATH"
        exit 1
        ;;
esac

# ---- Prompt for settings ----
INSTALL_DIR=""
LAUNCH_AFTER="y"

if [[ "$NOPROMPT" -eq 0 ]]; then
    echo "Installation settings:"
    read -rp "  Install method ($INSTALL_METHOD) [current]: " INSTALL_METHOD_INPUT
    INSTALL_METHOD="${INSTALL_METHOD_INPUT:-$INSTALL_METHOD}"
    read -rp "  Install directory [(default)]: " INSTALL_DIR
    read -rp "  Launch Flow after install? [y/n] (default: y): " LAUNCH_AFTER
    LAUNCH_AFTER="${LAUNCH_AFTER:-y}"
    echo ""
fi

# ---- Install ----
case "$INSTALL_METHOD" in
    deb)
        write_info "Installing .deb package..."
        if command -v apt-get >/dev/null 2>&1; then
            sudo apt-get update -qq
            sudo apt-get install -y "$INSTALLER_PATH"
        elif command -v dpkg >/dev/null 2>&1; then
            sudo dpkg -i "$INSTALLER_PATH"
            sudo apt-get install -f -y
        else
            write_error "Neither apt-get nor dpkg found."
            exit 1
        fi
        ;;
    rpm)
        write_info "Installing .rpm package..."
        if command -v dnf >/dev/null 2>&1; then
            sudo dnf install -y "$INSTALLER_PATH"
        elif command -v yum >/dev/null 2>&1; then
            sudo yum install -y "$INSTALLER_PATH"
        elif command -v rpm >/dev/null 2>&1; then
            sudo rpm -i "$INSTALLER_PATH"
        else
            write_error "No RPM package manager found."
            exit 1
        fi
        ;;
    snap)
        write_info "Installing .snap package..."
        if command -v snap >/dev/null 2>&1; then
            sudo snap install "$INSTALLER_PATH"
        else
            write_error "snap not found."
            exit 1
        fi
        ;;
    tar)
        write_info "Extracting .tar.gz package..."
        TAR_DEST="${INSTALL_DIR:-$HOME/.local/share/flow}"
        mkdir -p "$TAR_DEST"
        tar -xzf "$INSTALLER_PATH" -C "$TAR_DEST"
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
