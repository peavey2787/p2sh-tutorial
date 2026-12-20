#!/usr/bin/env bash
# Full validation: runs the whole tutorial, then lints both Rust crates
# with every warning treated as an error.
set -euo pipefail
cd "$(dirname "$0")"
bash run-tutorial-linux.sh testnet
for crate in p2sh-addr tutorial-tools; do
  echo "=== clippy: $crate ==="
  cargo clippy -q --manifest-path "$crate/Cargo.toml" --all-targets -- -D warnings
done
echo "All validation passed."
