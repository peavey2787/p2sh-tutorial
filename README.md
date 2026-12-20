# P2SH tutorial: generate your own Kaspa P2SH address

Read [P2SH-TUTORIAL.md](P2SH-TUTORIAL.md) and follow it step by step, or run every step at once:

| System | Command (in this folder) |
|---|---|
| Windows (PowerShell) | `.\run-tutorial-windows.cmd` |
| Linux | `./run-tutorial-linux.sh` |

The default network is testnet; add `simnet` after the command for simnet. The scripts accept testnet and simnet only.

**Scope:** P2SH addresses and simple spending conditions (who may spend). It does not implement a covenant, which would also restrict where the funds may go.

## You need

- Rust (https://rustup.rs)
- git
- On Windows, if building SilverScript complains about libclang: LLVM (https://llvm.org), with `LIBCLANG_PATH` pointing to its `bin` folder.

The first run links `rusty-kaspa-master` and `silverscript-master` if they sit next to this folder. Otherwise it downloads the tested versions from the official kaspanet repositories (rusty-kaspa v2.1.0, silverscript v1.0.2). The first build takes several minutes.

## Results

In the `output` folder:

| File | What it is |
|---|---|
| `hello-lock-address.txt` | the address of the practice contract (step 6) |
| `single-key-lock-address.txt` | the address of your single-key contract (step 7) |
| `*-redeem-script.hex` | the exact redeem scripts, one `name hex` line each: back these up (step 8) |
| `script-builder-demo.txt` | the same lock built without SilverScript (step 11) |

The first run creates a fresh key pair just for you in `keys/private-key.txt`. Keep it secret. Running again reuses it, so your single-key address stays the same.

## Before sharing this folder

Delete `keys/`, `output/` and the two source links (`rusty-kaspa-master`, `silverscript-master`). Zip tools follow the links and would pack several gigabytes. Deleting a link does not delete the folder it points to.

## Validation

`run-all-windows.cmd` and `run-all-linux.sh` run the whole tutorial, then lint both Rust crates with every warning treated as an error.

## Code

| Path | Purpose |
|---|---|
| `p2sh-addr/` | compiled contract JSON → P2SH address (steps 3-5) |
| `tutorial-tools/src/bin/keygen.rs` | new key pair + constructor-argument file |
| `tutorial-tools/src/bin/export-redeem.rs` | redeem script backup as hex |
| `tutorial-tools/src/bin/script-builder-demo.rs` | Layer 1 (by hand) and Layer 2 (ScriptBuilder) |
| `contracts/*.sil` | the SilverScript contracts |

Experimental, for learning on testnet. Not audited.
