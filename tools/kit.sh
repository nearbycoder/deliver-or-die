#!/usr/bin/env bash
# Build the Bloodshot model shop, export one GLB, then pack it for the browser.
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/env.sh
dest="$BLOODSHOT_HOME/src/examples/flagship/courierkit"
mkdir -p "$dest" assets/generated
cp bloodshot/courierkit/*.blood "$dest/"
( cd "$BLOODSHOT_HOME"
  scripts/bloodshot build courierkit
  ./target/courierkit --export-glb "$root/assets/generated/courierkit.glb" --at f0 )
node tools/pack.mjs
