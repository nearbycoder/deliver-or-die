#!/usr/bin/env bash
# Types, simulation and saves, then the built site in a browser. `--no-browser` skips the last part.
set -euo pipefail
cd "$(dirname "$0")/.."
npm run --silent typecheck & types=$!
node --test --test-reporter=dot tests/*.test.mjs & sim=$!
failed=0; wait "$types" || failed=1; wait "$sim" || failed=1
[[ $failed == 0 ]] || exit 1
[[ ${1:-} == --no-browser ]] || node tests/smoke.mjs
