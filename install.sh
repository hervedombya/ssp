#!/usr/bin/env bash
set -euo pipefail

REPO="https://github.com/scality/ssp.git"
INSTALL_DIR="$HOME/.ssp"
ZSHRC="$HOME/.zshrc"
SOURCE_LINE='source "$HOME/.ssp/ssp.zsh"'

# Install or update
if [[ -d "$INSTALL_DIR/.git" ]]; then
    echo "[ssp] Updating..."
    git -C "$INSTALL_DIR" pull --ff-only
else
    echo "[ssp] Installing..."
    git clone "$REPO" "$INSTALL_DIR"
fi

# Remove any previous ssp source lines, add the canonical one
if ! grep -qF '.ssp/ssp.zsh' "$ZSHRC" 2>/dev/null; then
    # Remove legacy source line if present
    sed -i '' '/source.*\.ssp\.zsh/d' "$ZSHRC" 2>/dev/null || true
    printf '\n# ssp — sshuttle platform connector\n%s\n' "$SOURCE_LINE" >> "$ZSHRC"
fi

echo ""
echo "[ssp] Installed. Run: source ~/.zshrc"
echo ""
echo "Quick start:"
echo "  ssp add <name> <user@bastion> <subnet/mask>"
echo "  ssp <name>"
