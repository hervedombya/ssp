# ssp — sshuttle platform connector
# https://github.com/scality/ssp
#
# Usage:
#   ssp <name>                              connect to saved platform
#   ssp <user@bastion> <subnet/mask>        ad-hoc connect
#   ssp list                                list saved platforms
#   ssp add <name> <user@bastion> <subnet>  save a platform
#   ssp remove <name>                       remove a platform
#   ssp status                              show active tunnels
#   ssp setup-keys <name>                   copy SSH key to bastion + Keychain (one-time)
#   ssp update                              pull latest version from GitHub

SSP_CONFIG="$HOME/.sshuttle-platforms"
SSP_INSTALL_DIR="$HOME/.ssp"

ssp() {
    case "$1" in
        list)       _ssp_list ;;
        add)        _ssp_add "$2" "$3" "$4" ;;
        remove)     _ssp_remove "$2" ;;
        status)     _ssp_status ;;
        setup-keys) _ssp_setup_keys "$2" ;;
        update)     _ssp_update ;;
        "")         _ssp_usage ;;
        *)          _ssp_connect "$@" ;;
    esac
}

_ssp_usage() {
    echo "ssp — sshuttle platform connector"
    echo ""
    echo "Usage:"
    echo "  ssp <name>                              connect to saved platform"
    echo "  ssp <user@bastion> <subnet/mask>        ad-hoc connect"
    echo "  ssp list                                list saved platforms"
    echo "  ssp add <name> <user@bastion> <subnet>  save a platform"
    echo "  ssp remove <name>                       remove a platform"
    echo "  ssp status                              show active tunnels"
    echo "  ssp setup-keys <name>                   copy SSH key to bastion + Keychain"
    echo "  ssp update                              pull latest version from GitHub"
}

_ssp_list() {
    if [[ ! -f "$SSP_CONFIG" ]] || ! grep -qv '^[[:space:]]*$' "$SSP_CONFIG" 2>/dev/null; then
        echo "No platforms saved. Use: ssp add <name> <user@bastion> <subnet/mask>"
        return
    fi
    printf "%-20s %-50s %s\n" "NAME" "BASTION" "SUBNET"
    printf "%-20s %-50s %s\n" "────────────────────" "──────────────────────────────────────────────────" "───────────────"
    grep -v '^#' "$SSP_CONFIG" | grep -v '^[[:space:]]*$' | while read -r name bastion subnet; do
        printf "%-20s %-50s %s\n" "$name" "$bastion" "$subnet"
    done
}

_ssp_add() {
    local name="$1" bastion="$2" subnet="$3"
    if [[ -z "$name" || -z "$bastion" || -z "$subnet" ]]; then
        echo "Usage: ssp add <name> <user@bastion> <subnet/mask>"
        return 1
    fi
    touch "$SSP_CONFIG"
    sed -i '' "/^$name /d" "$SSP_CONFIG"
    echo "$name $bastion $subnet" >> "$SSP_CONFIG"
    echo "[ssp] Saved: $name ($bastion -> $subnet)"
}

_ssp_remove() {
    local name="$1"
    if [[ -z "$name" ]]; then
        echo "Usage: ssp remove <name>"
        return 1
    fi
    if [[ -f "$SSP_CONFIG" ]]; then
        sed -i '' "/^$name /d" "$SSP_CONFIG"
        echo "[ssp] Removed: $name"
    fi
}

_ssp_status() {
    local found=false
    printf "%-20s %-45s %s\n" "PLATFORM" "BASTION" "SUBNET"
    printf "%-20s %-45s %s\n" "────────────────────" "─────────────────────────────────────────────" "───────────────"

    while IFS= read -r line; do
        local bastion subnet name
        bastion=$(echo "$line" | grep -o '\-r [^ ]*' | awk '{print $2}')
        subnet=$(echo "$line" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/[0-9]+' | tail -1)

        [[ -z "$bastion" || -z "$subnet" ]] && continue

        name="(ad-hoc)"
        if [[ -f "$SSP_CONFIG" ]]; then
            local match
            match=$(grep " $bastion $subnet" "$SSP_CONFIG" 2>/dev/null | awk '{print $1}' | head -1)
            [[ -n "$match" ]] && name="$match"
        fi
        printf "%-20s %-45s %s\n" "$name" "$bastion" "$subnet"
        found=true
    done < <(pgrep -af 'sshuttle.*-r' 2>/dev/null | grep -v 'firewall\|grep')

    [[ "$found" == false ]] && echo "  No active tunnels"
}

_ssp_setup_keys() {
    local name="$1"
    if [[ -z "$name" ]]; then
        echo "Usage: ssp setup-keys <name>"
        return 1
    fi
    if ! grep -q "^$name " "$SSP_CONFIG" 2>/dev/null; then
        echo "[ssp] Unknown platform: $name"
        return 1
    fi

    local bastion
    read -r _ bastion _ <<< "$(grep "^$name " "$SSP_CONFIG")"

    # Pick best available key
    local key=""
    for k in "$HOME/.ssh/id_ed25519" "$HOME/.ssh/id_ecdsa" "$HOME/.ssh/id_rsa"; do
        [[ -f "$k" ]] && key="$k" && break
    done
    if [[ -z "$key" ]]; then
        echo "[ssp] No SSH key found. Generate one with: ssh-keygen -t ed25519"
        return 1
    fi

    echo "[ssp] Copying ${key}.pub to $bastion (bastion password required once)"
    ssh-copy-id -i "${key}.pub" "$bastion" || return 1

    echo "[ssp] Adding key to macOS Keychain..."
    ssh-add --apple-use-keychain "$key"

    # Patch ~/.ssh/config if Keychain settings are missing
    local ssh_config="$HOME/.ssh/config"
    if ! grep -q "UseKeychain yes" "$ssh_config" 2>/dev/null; then
        printf "\nHost *\n  AddKeysToAgent yes\n  UseKeychain yes\n" >> "$ssh_config"
        echo "[ssp] Updated ~/.ssh/config with Keychain settings"
    fi

    echo "[ssp] Done. Future connections to '$name' will not require a password."
}

_ssp_update() {
    if [[ ! -d "$SSP_INSTALL_DIR/.git" ]]; then
        echo "[ssp] Not installed via git — cannot self-update."
        echo "[ssp] Install with: curl -fsSL https://raw.githubusercontent.com/scality/ssp/main/install.sh | bash"
        return 1
    fi
    echo "[ssp] Pulling latest version..."
    git -C "$SSP_INSTALL_DIR" pull --ff-only || {
        echo "[ssp] Update failed. Try manually: git -C ~/.ssp pull"
        return 1
    }
    source "$SSP_INSTALL_DIR/ssp.zsh"
    echo "[ssp] Done. Run 'source ~/.zshrc' to apply in all open shells."
}

_ssp_connect() {
    local bastion subnet

    # Named platform lookup
    if [[ -f "$SSP_CONFIG" ]] && grep -q "^$1 " "$SSP_CONFIG" 2>/dev/null; then
        read -r _ bastion subnet <<< "$(grep "^$1 " "$SSP_CONFIG")"
        echo "[ssp] Connecting to '$1': $bastion -> $subnet"
    elif [[ "$1" == *"@"* && -n "$2" ]]; then
        bastion="$1"
        subnet="$2"
    else
        _ssp_usage
        return 1
    fi

    # Auto-detect outbound interface
    local iface
    iface=$(route get 8.8.8.8 2>/dev/null | awk '/interface:/{print $2}')
    iface="${iface:-en0}"
    echo "[ssp] Interface: $iface"

    # Snapshot existing anchors so the watcher ignores pre-existing sshuttle sessions
    local existing_anchors
    existing_anchors=$(sudo -n pfctl -sr 2>/dev/null | grep -o 'sshuttle-[0-9]*' | tr '\n' ' ')

    # Start background watcher — fixes routes once the NEW sshuttle pf rules are live
    _ssp_route_watcher "$subnet" "$iface" "$existing_anchors" &
    local watcher_pid=$!

    trap "kill $watcher_pid 2>/dev/null; wait $watcher_pid 2>/dev/null; trap - INT EXIT" INT EXIT

    sshuttle -v -r "$bastion" "$subnet"

    kill $watcher_pid 2>/dev/null
    wait $watcher_pid 2>/dev/null
    trap - INT EXIT
    echo "[ssp] Disconnected."
}

_ssp_route_watcher() {
    local subnet="$1" iface="$2" existing="$3"
    local fixed=false
    local anchor

    while true; do
        # sudo -n: non-interactive, fails silently if sudo cache not warm yet (avoids SIGTTOU)
        # Only match anchors that didn't exist before this ssp session started
        anchor=$(sudo -n pfctl -sr 2>/dev/null | grep -o 'sshuttle-[0-9]*' | while read -r a; do
            [[ " $existing " != *" $a "* ]] && echo "$a" && break
        done)

        if [[ -n "$anchor" ]] && sudo -n pfctl -a "$anchor" -sr 2>/dev/null | grep -q "route-to lo0"; then
            if [[ "$fixed" == false ]]; then
                sleep 1  # Let pf rules fully settle before touching routes
                sudo -n route delete -net "$subnet" >/dev/null 2>&1
                sudo -n route add -net "$subnet" -interface "$iface" >/dev/null 2>&1
                fixed=true
                echo ""
                echo "[ssp] Routes fixed — tunnel ready on $subnet"
            fi
        else
            fixed=false
        fi

        sleep 2
    done
}

# Zsh tab completion
_ssp_complete() {
    local -a commands platforms

    commands=(
        'list:list saved platforms'
        'add:save a platform'
        'remove:remove a platform'
        'status:show active tunnels'
        'setup-keys:copy SSH key to bastion + Keychain (one-time)'
        'update:pull latest version from GitHub'
    )

    if [[ -f "$SSP_CONFIG" ]]; then
        while read -r name bastion subnet; do
            platforms+=("$name:$bastion -> $subnet")
        done < <(grep -v '^#' "$SSP_CONFIG" 2>/dev/null | grep -v '^[[:space:]]*$')
    fi

    if (( CURRENT == 2 )); then
        _describe 'platform or command' platforms -- 'commands' commands
    elif (( CURRENT == 3 )); then
        case $words[2] in
            remove|setup-keys) _describe 'platform' platforms ;;
        esac
    fi
}
compdef _ssp_complete ssp
