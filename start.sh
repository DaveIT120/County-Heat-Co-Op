#!/bin/sh
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

if [ -n "${GODOT_EXE:-}" ]; then
    engine=$GODOT_EXE
elif command -v godot4 >/dev/null 2>&1; then
    engine=godot4
elif command -v godot >/dev/null 2>&1; then
    engine=godot
else
    echo "Install Godot 4.5 or later, or set GODOT_EXE to the Godot executable." >&2
    exit 1
fi

"$engine" --headless --path "$project_dir" --import
exec "$engine" --path "$project_dir" "$@"
