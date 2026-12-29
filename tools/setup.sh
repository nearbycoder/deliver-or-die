#!/usr/bin/env bash
# Fetch the pinned compilers. Playing and changing the page needs none of this: `npm ci` is enough.
#   tools/setup.sh           Blood and a WebAssembly toolchain, for core/
#   tools/setup.sh --models  the above, plus Bloodshot and wgpu, for bloodshot/
set -euo pipefail
cd "$(dirname "$0")/.."; mkdir -p .tools/tmp
blood_version=0.0.25 sdk_version=35 shot=3688d04aaba64108dd1f66d80686ace3171840c2
case "$(uname -sm)" in
  'Linux x86_64') host=linux-x86_64 sum=0c5e90877eda2a174500dbe02f37b35b0c5e771a7e60919b3eb42cb517fd7e84 sdk=x86_64-linux sdksum=92848e3c1e3ba924d88489232ab916af7e7ff143ae9dd5f0e437ee0ba4e88d72 ;;
  'Linux aarch64') host=linux-arm64 sum=68a0dd09f4386ee8a39c4120857e015fc94afa1830ca98341bb7a0fb294b2249 sdk=arm64-linux sdksum=9f80f1cf1a9fcbcd205a9ac1f0a73b3e979b1f21a91838969429a4fd6401c76d ;;
  'Darwin arm64') host=macos-arm64 sum=d480f13c805a11a829297fd5dcc9cb0cef71fbcbbacae87725dd3edaabdbe566 sdk=arm64-macos sdksum=257b6c4cf1fa06006418c59e7c53a5ccf7d7020a8f18698ddef5550c17db3109 ;;
  *) echo "No pinned Blood build for $(uname -sm). See https://blood-lang.org/." >&2; exit 1 ;;
esac
check() { if command -v sha256sum >/dev/null; then echo "$1  $2" | sha256sum --check --quiet; else echo "$1  $2" | shasum -a 256 --check --quiet; fi; }
fetch() { # url sha folder strip
  [[ $(cat "$3/.pinned" 2>/dev/null || true) == "$2" ]] && return 0
  local tmp; tmp=$(mktemp -d "$PWD/.tools/fetch.XXXXXX"); echo "fetching ${1##*/}"
  curl -fLsS --retry 3 --proto '=https' "$1" -o "$tmp/file.tar.gz"; check "$2" "$tmp/file.tar.gz"; mkdir "$tmp/out"; tar -xzf "$tmp/file.tar.gz" --strip-components="$4" -C "$tmp/out"; echo "$2" > "$tmp/out/.pinned"
  if [[ -e "$3" ]]; then mv "$3" "$tmp/old"; fi; mv "$tmp/out" "$3"; rm -rf "$tmp"
}
fetch "https://github.com/anomalyco/blood/releases/download/v$blood_version/blood-$blood_version-$host.tar.gz" "$sum" ".tools/blood-$blood_version" 0 &
one=$!; fetch "https://github.com/WebAssembly/wasi-sdk/releases/download/wasi-sdk-$sdk_version/wasi-sdk-$sdk_version.0-$sdk.tar.gz" "$sdksum" ".tools/wasi-sdk-$sdk_version" 1 &
two=$!; wait "$one"; wait "$two"
source tools/env.sh; blood --version
[[ ${1:-} == --models ]] || exit 0
if [[ ! -d "$BLOODSHOT_HOME" ]]; then
  git init --quiet "$BLOODSHOT_HOME"; git -C "$BLOODSHOT_HOME" remote add origin https://github.com/anomalyco/bloodshot.git; git -C "$BLOODSHOT_HOME" fetch --quiet --depth=1 origin "$shot"; git -C "$BLOODSHOT_HOME" checkout --quiet --detach FETCH_HEAD
fi
if [[ $(uname -sm) == 'Linux x86_64' && ! -f "$WGPU_HOME/include/webgpu/webgpu.h" ]]; then
  curl -fLsS --retry 3 https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux-x86_64-release.zip -o .tools/wgpu.zip; check 95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a .tools/wgpu.zip; mkdir -p "$WGPU_HOME"; unzip -q -o .tools/wgpu.zip -d "$WGPU_HOME"
fi
"$BLOODSHOT_HOME/scripts/bloodshot" setup --no-oidn
