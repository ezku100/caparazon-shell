#!/bin/sh
# Compila el backend Go de Caparazón Shell en backend/bin/.
set -eu
repo="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
out="${1:-$repo/backend/bin}"
go_bin="${GO:-}"
if [ -z "$go_bin" ]; then
    if [ -x /tmp/opencode/go/bin/go ]; then
        go_bin=/tmp/opencode/go/bin/go
    elif command -v go >/dev/null 2>&1; then
        go_bin="$(command -v go)"
    else
        echo "build-backend: falta Go (instala go o define GO=...)" >&2
        exit 1
    fi
fi
mkdir -p "$out"
cd "$repo/backend"
export CGO_ENABLED=0
for cmd in cmd/*; do
    [ -d "$cmd" ] || continue
    name="$(basename "$cmd")"
    "$go_bin" build -trimpath -buildvcs=false -o "$out/$name" "./$cmd"
done
