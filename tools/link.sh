#!/usr/bin/env bash
# Links the repository's KeystoneKeep/ folder into a game client's AddOns
# folder, so that edits show up after a /reload.
#
# Usage: tools/link.sh [client-folder]     (default: _classic_era_)
#
# The install root (the folder that holds _classic_era_/ and _forever_/)
# comes from the KK_WOW_DIR environment variable, or from a line
# KK_WOW_DIR=<path> in tools/local.conf, which git ignores.
set -euo pipefail

tools_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_dir="$(dirname "$tools_dir")"
src="$repo_dir/KeystoneKeep"
client="${1:-_classic_era_}"

if [[ ! "$client" =~ ^_[a-z_]+_$ ]]; then
    echo "error: '$client' does not look like a client folder such as _classic_era_" >&2
    exit 1
fi

root="${KK_WOW_DIR:-}"
if [[ -z "$root" && -f "$tools_dir/local.conf" ]]; then
    root="$(sed -n 's/^[[:space:]]*KK_WOW_DIR[[:space:]]*=[[:space:]]*//p' "$tools_dir/local.conf" | tail -n 1)"
    root="${root%\"}"; root="${root#\"}"
    root="${root%\'}"; root="${root#\'}"
fi
if [[ -z "$root" ]]; then
    echo "error: set KK_WOW_DIR, or write KK_WOW_DIR=<install root> to tools/local.conf" >&2
    exit 1
fi

addons="$root/$client/Interface/AddOns"
dest="$addons/KeystoneKeep"

if [[ ! -f "$src/KeystoneKeep.toc" ]]; then
    echo "error: $src/KeystoneKeep.toc not found" >&2
    exit 1
fi
if [[ ! -d "$addons" ]]; then
    echo "error: $addons does not exist; start that client once, or check the install root" >&2
    exit 1
fi

if [[ -L "$dest" ]]; then
    current="$(readlink "$dest")"
    if [[ "$current" == "$src" ]]; then
        echo "already linked: $dest -> $src"
        exit 0
    fi
    echo "replacing link: $dest -> $current"
    rm "$dest"
elif [[ -e "$dest" ]]; then
    echo "error: $dest exists and is not a link; move it away first" >&2
    exit 1
fi

echo "linking: $dest -> $src"
ln -s "$src" "$dest"
