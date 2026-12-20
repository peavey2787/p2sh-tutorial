#!/usr/bin/env bash
# Runs the whole P2SH tutorial (steps 6-11) in one go.
#   ./run-tutorial-linux.sh [testnet|mainnet|simnet]     (default: testnet)
# Results go to the "output" folder; your test private key goes to "keys".
set -euo pipefail
cd "$(dirname "$0")"
NET="${1:-testnet}"
case "$NET" in testnet|mainnet|simnet) ;; *) echo "Unknown network: $NET (use testnet, mainnet or simnet)"; exit 1 ;; esac

# source <folder> <official repository> <branch or tag>
# Uses the folder if it is here; else links the copy next to this tutorial
# folder if there is one; else downloads the official repository.
source_dir() {
  if [ -f "$1/Cargo.toml" ]; then return; fi
  if [ -f "../$1/Cargo.toml" ]; then ln -s "../$1" "$1"; echo "Linked ../$1"; return; fi
  git clone --depth 1 --branch "$3" "$2" "$1"
  # A fresh rusty-kaspa clone pins crates by its own lockfile (some are yanked
  # from crates.io since), so the helpers start from that lockfile.
  if [ "$1" = rusty-kaspa-master ]; then
    cp rusty-kaspa-master/Cargo.lock p2sh-addr/Cargo.lock
    cp rusty-kaspa-master/Cargo.lock tutorial-tools/Cargo.lock
  fi
  if [ "$1" = silverscript-master ]; then
    cargo update --manifest-path silverscript-master/Cargo.toml -p kaspa-hashes --precise 2.1.1
  fi
}

# verify_version <folder> <tested tag>
# Warns when the folder is not a git checkout of the tag this tutorial was tested with.
verify_version() {
  if [ "$(git -C "$1" describe --tags --exact-match 2>/dev/null)" != "$2" ]; then
    echo "WARNING: $1 is not a git checkout of the tested tag $2. It will still be used, but results may differ from the tutorial."
  fi
}

echo "=== Getting the official Kaspa sources (only the first time) ==="
source_dir rusty-kaspa-master https://github.com/kaspanet/rusty-kaspa v2.1.0
source_dir silverscript-master https://github.com/kaspanet/silverscript v1.0.2
verify_version rusty-kaspa-master v2.1.0
verify_version silverscript-master v1.0.2
mkdir -p output keys

echo "=== Step 6: compile HelloLock and make its P2SH address ==="
cargo run --release -q --manifest-path silverscript-master/Cargo.toml -p silverscript-lang --bin silverc -- contracts/hello-lock.sil --constructor-args contracts/hello-lock-args.json -o contracts/hello-lock.json
cargo run --release -q --manifest-path p2sh-addr/Cargo.toml -- contracts/hello-lock.json "$NET" > output/hello-lock-address.txt
cat output/hello-lock-address.txt

echo "=== Step 7: make a key pair, compile SingleKeyLock, make its P2SH address ==="
if [ -f keys/private-key.txt ]; then
  echo "Using the existing key in keys/private-key.txt"
else
  cargo run --release -q --manifest-path tutorial-tools/Cargo.toml --bin keygen -- keys/private-key.txt contracts/single-key-lock-args.json
fi
cargo run --release -q --manifest-path silverscript-master/Cargo.toml -p silverscript-lang --bin silverc -- contracts/single-key-lock.sil --constructor-args contracts/single-key-lock-args.json -o contracts/single-key-lock.json
cargo run --release -q --manifest-path p2sh-addr/Cargo.toml -- contracts/single-key-lock.json "$NET" > output/single-key-lock-address.txt
cat output/single-key-lock-address.txt

echo "=== Step 8: back up the exact redeem scripts ==="
cargo run --release -q --manifest-path tutorial-tools/Cargo.toml --bin export-redeem -- contracts/hello-lock.json output/hello-lock-redeem-script.hex
cargo run --release -q --manifest-path tutorial-tools/Cargo.toml --bin export-redeem -- contracts/single-key-lock.json output/single-key-lock-redeem-script.hex

echo "=== Step 11: the same kind of lock built without SilverScript ==="
cargo run --release -q --manifest-path tutorial-tools/Cargo.toml --bin script-builder-demo -- contracts/single-key-lock-args.json "$NET" > output/script-builder-demo.txt
cat output/script-builder-demo.txt

echo
echo 'Done. Your addresses and backups are in the "output" folder.'
echo "Your private key is in keys/private-key.txt: keep it secret."
