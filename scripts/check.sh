#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
ran=0

if [[ -f $root/bridge/package.json ]]; then
  echo "== bridge"
  npm --prefix "$root/bridge" run --silent check
  ran=1
fi

if [[ -f $root/device/Cargo.toml ]]; then
  echo "== device"
  manifest="$root/device/Cargo.toml"
  cargo fmt --manifest-path "$manifest" --all -- --check
  cargo clippy --manifest-path "$manifest" -p inkgate-core --all-targets -- -D warnings
  cargo test --manifest-path "$manifest" -p inkgate-core
  ran=1
fi

if [[ $ran -eq 0 ]]; then
  echo "check: nothing to check yet (no bridge/package.json, no device/Cargo.toml)"
fi
echo "check: OK"
