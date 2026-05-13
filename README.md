# ssp — sshuttle platform connector

A zero-friction CLI to connect to any platform through a bastion using [sshuttle](https://github.com/sshuttle/sshuttle). Save platform configs by name, auto-fix macOS routing issues, and set up Touch ID authentication — all in one command.

## Requirements

- macOS
- [sshuttle](https://github.com/sshuttle/sshuttle): `brew install sshuttle`
- zsh (default on macOS)

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/scality/ssp/main/install.sh | bash
source ~/.zshrc
```

## Quick Start

```bash
# Save a platform
ssp add artesca-prod rescue@5.196.38.241 192.168.16.0/24

# Connect (routes fixed automatically)
ssp artesca-prod

# Copy your SSH key to the bastion — type password once, use Touch ID after
ssp setup-keys artesca-prod
```

## Commands

| Command | Description |
|---|---|
| `ssp <name>` | Connect to a saved platform |
| `ssp <user@bastion> <subnet/mask>` | Ad-hoc connect without saving |
| `ssp list` | List saved platforms |
| `ssp add <name> <user@bastion> <subnet>` | Save a platform |
| `ssp remove <name>` | Remove a saved platform |
| `ssp status` | Show active tunnels |
| `ssp setup-keys <name>` | One-time SSH key + Keychain setup |
| `ssp update` | Pull latest version from GitHub |

Tab completion is included — `ssp <TAB>` shows your saved platforms and commands.

## One-Time SSH Key Setup

Tired of typing the bastion password every time? Run this once per platform:

```bash
ssp setup-keys artesca-prod
```

This will:
1. Copy your SSH public key to the bastion (requires password once)
2. Store your key passphrase in the macOS Keychain
3. Configure `~/.ssh/config` for automatic Keychain unlock

After this, connecting uses Touch ID instead of a password.

## Platform Config

Platforms are stored in `~/.sshuttle-platforms` — one line per platform:

```
artesca-prod  rescue@5.196.38.241                              192.168.16.0/24
artesca-ci    yanjin.cheng@bastion-01.dmz.artesca-ci.scality.net  192.168.14.0/24
```

You can edit this file directly or use `ssp add` / `ssp remove`.

## How It Works

sshuttle tunnels TCP traffic through a bastion using SSH, but macOS's kernel route cache can cause traffic to bypass the pf interception rules. ssp runs a background watcher that detects when sshuttle's pf rules are live and automatically flushes and re-adds the route — no manual steps needed.

## Update

```bash
ssp update
```

Or re-run the install script.
