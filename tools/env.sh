# Source from the repository root. Everything pinned lives in .tools or an override.
root="$PWD"
export BLOODSHOT_HOME="${BLOODSHOT_HOME:-$root/.tools/bloodshot}"
export WGPU_HOME="${WGPU_HOME:-$root/.tools/wgpu}"
export TMPDIR="$root/.tools/tmp"
mkdir -p "$TMPDIR"
export PATH="$root/.tools/blood-0.0.25:$root/.tools/wasi-sdk-35/bin:$HOME/.blood/bin:$PATH"
