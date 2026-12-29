#!/usr/bin/env bash
# Compile the Blood simulation to WebAssembly. Pass an output path to build somewhere else.
set -euo pipefail
cd "$(dirname "$0")/.."; . tools/env.sh
out="${1:-$root/assets/generated/core.wasm}"; mkdir -p "$(dirname "$out")"; sdk="$root/.tools/wasi-sdk-35/bin"
if [[ -x "$sdk/clang" ]]; then export BLOOD_CC="$sdk/clang" BLOOD_WASM_LD="$sdk/wasm-ld"; fi
export BLOOD_RT_NOCACHE=1
(cd core && blood build . --target wasm32-unknown-unknown --emit cdylib --release --lto full -o "$out")
chmod 644 "$out"; wc -c < "$out" | awk '{print "core.wasm", int($1/1024), "KiB"}'
