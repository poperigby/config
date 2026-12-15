#!/usr/bin/env bash
# Mirrors the VODKA release tree from the Nix store into a writable folder and
# runs a program from there. Upstream expects vodka.exe in a writable folder:
# it writes runtimes and mods beside it, and VISE's xinput1_4.dll proxy must sit
# beside it and takes its root (vise.ini, vise.log, plugins/, scripts/) from its
# own folder. Only the entries listed in .store-entries are replaced, so
# everything else in the folder (runtimes, mods, VISE's files) is kept. VISE is
# installed by hand into this folder.
#
# TODO: re-assess this script, and tell the user, if upstream adds an option for
# the runtime/root directory (vodka-linux-amd for the launcher and core, VISE for
# its proxy root) or a way to run vodka.exe from a writable copy. Either would
# make this mirror unnecessary.
#
# Usage: vodka-exec <path inside the tree> [args...]
set -euo pipefail

src="@appDir@"
dest="${XDG_DATA_HOME:-$HOME/.local/share}/vodka-app"

if [[ "$(cat "$dest/.store-path" 2>/dev/null || true)" != "$src" ]]; then
    mkdir -p "$dest"
    if [[ -f "$dest/.store-entries" ]]; then
        while IFS= read -r name; do
            rm -rf "${dest:?}/$name"
        done <"$dest/.store-entries"
    fi
    : >"$dest/.store-entries"
    for entry in "$src"/* "$src"/.[!.]*; do
        [[ -e "$entry" ]] || continue
        name="$(basename "$entry")"
        rm -rf "${dest:?}/$name"
        cp -r "$entry" "$dest/$name"
        chmod -R u+w "$dest/$name"
        printf '%s\n' "$name" >>"$dest/.store-entries"
    done
    printf '%s\n' "$src" >"$dest/.store-path"
fi

target="$1"
shift
exec "$dest/$target" "$@"
