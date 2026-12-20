# Generating a Kaspa P2SH Address from a Script

## Before We Begin: Understanding the Layers of Kaspa Script Development

Before generating a P2SH address, it helps to understand how the pieces fit together. Think of it as three layers, starting with the most fundamental.

### Layer 1: Opcodes and the Kaspa Virtual Machine

At the lowest level, scripts are made up of instructions called opcodes.

These are the individual operations that the Kaspa Script engine understands and executes. They can perform operations such as checking signatures, comparing values, manipulating data on the stack, and evaluating conditions.

Ultimately, regardless of which development tools you use, the script must become a sequence of instructions that the network can execute at this lowest layer. This is the foundation everything else builds upon.

### Layer 2: ScriptBuilder

Writing every opcode and manually arranging every data push would quickly become tedious and error-prone. That’s where Kaspa’s ScriptBuilder comes in.

Provided through the kaspa-txscript Rust crate, ScriptBuilder gives developers a programmatic way to construct scripts without having to manually assemble every byte.

Instead of directly writing the serialized script, developers can use higher-level methods to add instructions and push data onto the script stack. It makes script construction considerably easier while still giving developers direct control over the underlying operations. It is a tool for constructing scripts that the Kaspa Script engine understands.

### Layer 3: SilverScript

SilverScript takes things another step further.

Rather than requiring developers to construct scripts instruction by instruction, SilverScript provides a higher-level programming language specifically designed for writing Kaspa scripts and contracts.

Developers can write readable contract definitions, define parameters, create entry points, and express spending conditions without manually assembling the underlying opcodes.

The SilverScript compiler, silverc, then translates that source code into compiled script bytecode and associated contract information. This is particularly useful when building more sophisticated spending conditions, including multi-signature arrangements, hashlocks, and covenants.

For developers, it means they can focus much more on what a contract should do instead of manually managing every low-level scripting operation.

### Why are these tools separate?

You might reasonably ask: If SilverScript can compile contracts into executable script bytecode, why doesn’t it simply generate the final P2SH address too?

The answer is that these tools have different responsibilities:

- SilverScript is concerned with expressing and compiling contract logic.
- kaspa-txscript provides the functionality for constructing and working with Kaspa scripts.
- kaspa-addresses handles the encoding of those scripts or their hashes into Kaspa addresses.

These are separate stages of a larger process, rather than three competing ways of doing the same thing. Keeping them separate also has practical advantages. A developer might want to construct a script directly with Rust without using SilverScript at all. Another developer might prefer SilverScript for its readable syntax and compiler support, then use Rust tooling to handle the resulting bytecode. Neither approach needs to depend on the other.

### Putting it all together

Here’s the relationship:

- **Opcodes:** The fundamental instructions understood by the script engine.
- **ScriptBuilder:** A Rust tool for programmatically assembling those instructions into scripts.
- **SilverScript:** A higher-level language that compiles readable contract definitions into script bytecode.
- **P2SH construction:** A separate step that hashes the exact redeem script and constructs the corresponding Pay-to-Script-Hash locking script.
- **Address encoding:** Converts the ScriptHash into a human-readable Kaspa address.

You can think of it like building with increasingly convenient tools. You can work directly with the individual building blocks, use a toolkit to assemble them, or use a higher-level language that handles much of the construction for you, but the final result still has to be a script the network can understand and execute.

That’s the important connection: SilverScript doesn’t create a different kind of Kaspa script. It makes writing Kaspa scripts easier. That’s exactly why we can take the bytecode produced by SilverScript, use Rust’s Kaspa libraries to construct a P2SH address from it, and ultimately use that same script when spending the funds.

## Introduction

Kaspa supports Pay-to-Script-Hash (P2SH) addresses, which allow funds to be locked behind a script rather than a conventional public-key address. This opens up some interesting possibilities for building custom spending conditions, multi-signature arrangements, time-based restrictions, hashlocks, and more complex covenant-style contracts.

However, there is one important detail when working with Kaspa:

Neither silverc nor kaspa-cli.exe provides a built-in command to directly convert compiled SilverScript bytecode into a P2SH address.

silverc compiles SilverScript contracts and produces JSON artifacts containing the compiled bytecode and associated contract information. kaspa-cli.exe handles wallet operations and standard address management.

To connect these pieces, we can use the Rust crates from rusty-kaspa and write a small helper program of our own. This tutorial walks through the entire process.

> **Scope of this tutorial.** It shows how to build P2SH addresses and simple spending conditions: who may spend. It does **not** implement or demonstrate a covenant. A covenant goes one step further: it also restricts what the spending transaction can do with the funds, for example requiring them to continue into an approved successor contract, or limiting the amount that can be paid out. (A timelock alone, "only after a delay", is an ordinary spending condition, not a covenant, though the two are often combined.) Kaspa's covenant opcodes let a script inspect the spending transaction's outputs to enforce rules like these. The addresses you build here are the starting point for that, but none of the examples restrict outputs.

## 1. Understanding what we’re generating

A P2SH address represents a hash-based commitment to a redeem script.

The general process is:

1. Create or compile a redeem script.
2. Hash the exact redeem script bytes.
3. Construct a P2SH locking script using that hash.
4. Encode the resulting script hash as a Kaspa ScriptHash address.

The resulting address uses the P2SH `p` prefix.

Depending on the network, examples of the address prefixes include:

- `kaspatest:p...` for testnet.
- `kaspasim:p...` for simnet.
- `kaspa:p...` for mainnet.

The important concept is that the address commits to the redeem script, not to the SilverScript source file or its filename. If even one byte changes, the resulting hash changes, and the address will be different.

## 2. What software do we need?

Our implementation uses:

- Rust.
- rusty-kaspa.
- kaspa-addresses.
- kaspa-txscript.
- silverc when compiling SilverScript contracts.
- A small custom Rust program to generate addresses.

For this example, our working directory is:

```
C:\Users\[USERNAME_HERE]\Downloads\p2sh-tutorial
```

This is the folder you get by cloning or downloading this tutorial's repository. It contains:

- contracts
- silverscript-master
- rusty-kaspa-master

The two source folders are the official Kaspa repositories, at the versions this tutorial was tested with. The run scripts in step 6 fetch them for you, or you can get them yourself:

```powershell
git clone --depth 1 --branch v2.1.0 https://github.com/kaspanet/rusty-kaspa rusty-kaspa-master
git clone --depth 1 --branch v1.0.2 https://github.com/kaspanet/silverscript silverscript-master
```

We will create another directory alongside these projects called p2sh-addr. (The repository already contains the finished p2sh-addr, so if you cloned it you can skip `cargo new` and just read steps 3–5 to see how it was made.)

## 3. Create the P2SH address helper

Open PowerShell in the working directory.

Run:

```powershell
cargo new --bin ".\p2sh-addr"
```

This creates a small Rust binary project.

You should now have:

```
p2sh-tutorial/
├── contracts/
├── silverscript-master/
├── rusty-kaspa-master/
└── p2sh-addr/
    ├── Cargo.toml
    └── src/
        └── main.rs
```

We are deliberately keeping this helper separate from SilverScript. It doesn’t need to know how to compile contracts. Its job is to take compiled bytecode and produce a Kaspa P2SH address.

## 4. Configure the Rust dependencies

Open:

```
p2sh-addr/Cargo.toml
```

Replace its contents with:

```toml
[package]
name = "p2sh-addr"
version = "0.1.0"
edition = "2021"

[dependencies]
kaspa-addresses = {
    path = "../rusty-kaspa-master/crypto/addresses"
}

kaspa-txscript = {
    path = "../rusty-kaspa-master/crypto/txscript"
}

serde = { version = "1.0", features = ["derive"] }
serde_json = "1.0"
```

These dependencies give us the necessary functionality:

- **kaspa-txscript:** Provides the functionality for constructing the P2SH locking script from the redeem script.
- **kaspa-addresses:** Provides Kaspa address encoding, including the ScriptHash address version.
- **serde and serde_json:** Allow us to read the compiled SilverScript JSON artifact.

If your particular rusty-kaspa checkout has a different directory structure, adjust the local dependency paths accordingly.

## 5. Write the address-generation program

Open:

```
p2sh-addr/src/main.rs
```

Replace its contents with:

```rust
use kaspa_addresses::Prefix;
use kaspa_txscript::{extract_script_pub_key_address, pay_to_script_hash_script};
use serde::Deserialize;
use std::collections::BTreeMap;
use std::env;
use std::fs;

#[derive(Deserialize)]
struct CompiledBlock {
    bytecode: Vec<u8>,
}

#[derive(Deserialize)]
struct ContractEntry {
    compiled: CompiledBlock,
}

#[derive(Deserialize)]
struct Artifact {
    contracts: BTreeMap<String, ContractEntry>,
}

fn main() {
    let args: Vec<String> = env::args().collect();

    if args.len() < 3 {
        eprintln!(
            "Usage: p2sh-addr <compiled-contract.json> \
             <testnet|simnet|mainnet>"
        );
        std::process::exit(1);
    }

    let raw = fs::read_to_string(&args[1])
        .expect("failed to read compiled contract JSON");

    let artifact: Artifact = serde_json::from_str(&raw)
        .expect("failed to parse compiled contract JSON");

    let prefix = match args[2].as_str() {
        "testnet" => Prefix::Testnet,
        "simnet" => Prefix::Simnet,
        "mainnet" => Prefix::Mainnet,
        other => panic!("unsupported network prefix: {other}"),
    };

    for (name, entry) in artifact.contracts {
        let p2sh_spk =
            pay_to_script_hash_script(&entry.compiled.bytecode);

        let addr = extract_script_pub_key_address(&p2sh_spk, prefix)
            .expect("failed to encode the P2SH address");

        println!("{name}: {addr}");
    }
}
```

This program performs four operations:

1. Reads the compiled JSON artifact.
2. Extracts the compiled bytecode for each contract.
3. Passes the bytecode to pay_to_script_hash_script.
4. Encodes the resulting script as a Kaspa ScriptHash address.

One important implementation detail: this example uses the API shape from rusty-kaspa 2.1.0. When adapting it to another rusty-kaspa revision, verify the exact types accepted by the P2SH and address helpers.

> **Correction to the code above:** an earlier version of this program passed the whole P2SH locking script (35 bytes) to `Address::new`, but a ScriptHash address must contain only the 32-byte script hash, so it produced a wrong address. The program now uses `extract_script_pub_key_address` from kaspa-txscript, the same function the Kaspa node uses to turn a locking script into an address. It finds the hash inside the locking script and encodes it with the right prefix and version. The finished program is also in this folder at `p2sh-addr/src/main.rs`.

## 6. Build and generate your first P2SH address

### Two ways to follow along

From here on you can use either:

- **By hand:** type the commands below in the p2sh-tutorial folder, one step at a time.
- **Automated:** run everything at once from the p2sh-tutorial folder:

  | System | Command |
  |---|---|
  | Windows | `.\run-tutorial-windows.cmd` |
  | Linux | `./run-tutorial-linux.sh` |

The scripts run exactly the commands shown in this guide, on testnet (add `simnet` after the command for simnet), and save the results in the `output` folder. If a manual step goes wrong, run the script and compare your results with its results. The commands below assume you are in the p2sh-tutorial folder.

### Our folder

This tutorial folder is our working directory. It contains:

```
p2sh-tutorial/
├── P2SH-TUTORIAL.md         this guide
├── README.md                quick start
├── run-tutorial-windows.cmd runs every step on Windows
├── run-tutorial-linux.sh    runs every step on Linux
├── contracts/
│   ├── hello-lock.sil           our first contract (step 6)
│   ├── hello-lock-args.json     its constructor argument
│   └── single-key-lock.sil      the single-key contract (step 7)
├── p2sh-addr/               the address helper from steps 3-5
├── tutorial-tools/          three small helpers: keygen, export-redeem, script-builder-demo
├── rusty-kaspa-master/      official Kaspa source (added by the run script)
└── silverscript-master/     official SilverScript source (added by the run script)
```

The repository ships with no keys and no generated files: your key pair and addresses are created fresh on your computer.

The two official source folders are not included, because they are large. The first time you run a run script, it links them if copies already sit next to the p2sh-tutorial folder (in the same parent folder). Otherwise it downloads the tested versions from the official repositories:

- https://github.com/kaspanet/rusty-kaspa (tag v2.1.0)
- https://github.com/kaspanet/silverscript (tag v1.0.2)

If you work by hand, clone them as shown in step 2 first.

The run scripts check this. A folder that is a git checkout at a different tag, or a downloaded copy with no git history, still works, but the script prints a warning that its version is not the tested one. Your results may then differ from the ones shown here; download the tagged release if you want an exact match.

> **Before zipping or sharing this folder,** delete the `rusty-kaspa-master` and `silverscript-master` links, and the `keys` and `output` folders. A zip tool follows the links and would pack both full source trees, several gigabytes. Deleting a link does not delete the folder it points to.

### Our first contract: HelloLock

To learn the mechanics, we start with the simplest possible contract. Open `contracts/hello-lock.sil`:

```
pragma silverscript ^0.1.0;

contract HelloLock(int secretNumber) {
    entry unlock(int guess) {
        require(guess == secretNumber);
    }
}
```

In plain words: the contract takes one number when it is compiled (the constructor argument, `secretNumber`). It has one way to spend (the entry point, `unlock`), which succeeds only if the spender supplies the same number.

This is a practice lock, not a safe one. When the funds are spent, the script is revealed and anyone can read the number. Never send real funds to it. We use it because it has no keys, so you can focus on the steps.

The constructor argument is in `contracts/hello-lock-args.json`:

```json
[
  { "kind": "int", "value": 7 }
]
```

### Compile it

```powershell
cargo run --release `
  --manifest-path ".\silverscript-master\Cargo.toml" `
  -p silverscript-lang `
  --bin silverc -- `
  ".\contracts\hello-lock.sil" `
  --constructor-args ".\contracts\hello-lock-args.json" `
  -o ".\contracts\hello-lock.json"
```

The first build takes several minutes. Later runs are quick.

### Generate the address

```powershell
cargo run --release `
  --manifest-path ".\p2sh-addr\Cargo.toml" -- `
  ".\contracts\hello-lock.json" `
  testnet
```

The helper reads `contracts/hello-lock.json`. Specifically, it extracts:

```
contracts
  └── HelloLock
      └── compiled
          └── bytecode
```

The bytecode is the redeem script that we are committing to.

The helper then constructs the P2SH locking script and prints the resulting address:

```
HelloLock: kaspatest:pza3tusaj095hsytt6swn0hdn6ltt956xrymzehayvtc90j3jaazsk6kxllhl
```

With the same contract and the same number 7, you get the same address, on any computer. That is the point: the address is a commitment to the exact script bytes. Change 7 to 8 in `hello-lock-args.json`, compile again and generate again, and the address changes completely.

For simnet, use `simnet` instead of `testnet`. The helper also accepts `mainnet`, but this tutorial stays on testnet and simnet: nothing here is meant to hold real funds.

**Important:** Generating an address does not deploy a contract or create a UTXO. It only derives an address from the script. Funds must actually be sent to that address before there is anything to spend.

## 7. Configure a contract with a whitelisted public key

For this example, we’re going to keep things simple.

Instead of using multiple contracts or requiring multiple signatures, we’ll create a single contract with one spending condition: funds can only be spent by someone who can produce a valid signature from a specific public key.

First, generate a key pair. The key pair consists of:

- **Private key:** Kept secret. Used to sign spending transactions.
- **Public key:** Included in the contract. Used to verify signatures.

Run our key generator (create the `keys` folder first if it does not exist: `mkdir keys`):

```powershell
cargo run --release `
  --manifest-path ".\tutorial-tools\Cargo.toml" `
  --bin keygen -- `
  ".\keys\private-key.txt" `
  ".\contracts\single-key-lock-args.json"
```

It prints your new public key and writes two files:

- **`keys/private-key.txt`:** your private key, as hex. Keep it secret. Never share it and never put it in a public repository or a zip you share. The generator refuses to overwrite an existing key file, so you cannot replace a key that may already guard funds by accident.
- **`contracts/single-key-lock-args.json`:** your public key, written as the contract's constructor argument:

  ```
  [
    {
      "kind": "bytes",
      "value": [ 32 numbers, one per byte of the public key ]
    }
  ]
  ```

The key is a Schnorr key on the secp256k1 curve, the kind Kaspa's `checkSig` verifies. Its 32-byte public key is the "x-only" form. This generator is for learning on testnet. For real funds, use keys from a proper wallet.

### The contract

Open `contracts/single-key-lock.sil`:

```
pragma silverscript ^0.1.0;

contract SingleKeyLock(pubkey owner) {
    entry unlock(sig ownerSig) {
        require(checkSig(ownerSig, owner));
    }
}
```

Conceptually, the contract works like this:

```
Contract:
    Whitelisted public key: owner

    Entry point: unlock(ownerSig)

    Requirement:
        Verify ownerSig against owner
```

When someone attempts to spend the funds, they must provide a valid signature corresponding to the public key embedded in the contract.

Without the matching private key, they cannot satisfy that requirement.

This is a basic signature lock, not a vault and not a covenant. It controls only *who* can spend. Once the owner signs, the funds can go anywhere. A covenant version would add rules on the spending transaction's outputs, for example "only to a recovery address" or "at most this much per spend", which is what makes real vault designs possible.

### Compile the contract

We supply the public key through the constructor-argument file the key generator wrote:

```powershell
cargo run --release `
  --manifest-path ".\silverscript-master\Cargo.toml" `
  -p silverscript-lang `
  --bin silverc -- `
  ".\contracts\single-key-lock.sil" `
  --constructor-args ".\contracts\single-key-lock-args.json" `
  -o ".\contracts\single-key-lock.json"
```

The resulting JSON contains the compiled contract bytecode that we’ll use to generate our P2SH address.

The important thing is that the public key is now part of the compiled contract.

Changing the constructor argument to a different public key changes the compiled script and therefore changes the resulting P2SH address. That is why your address will differ from anyone else's: your key is different.

### Generate the address

Now run our Rust helper:

```powershell
cargo run --release `
  --manifest-path ".\p2sh-addr\Cargo.toml" -- `
  ".\contracts\single-key-lock.json" `
  testnet
```

The program extracts the compiled bytecode, constructs the P2SH locking script, and generates the corresponding Kaspa address.

We now have a P2SH address whose spending condition requires authorization from our whitelisted public key.

We can share the address without sharing the private key.

Anyone can send funds to it, but only someone capable of satisfying the contract’s spending conditions can spend those funds.

## 8. What exactly must we retain to spend from this address?

This is arguably the most important part of the entire process.

Generating a P2SH address is relatively straightforward.

Being able to spend from it later requires retaining the correct information.

A P2SH address does not contain the redeem script. It contains a commitment to the script.

Therefore, you must preserve the exact redeem script bytes used to generate the address.

For our example, the redeem script is located in `contracts/single-key-lock.json`. The relevant JSON path is:

```
contracts
  └── SingleKeyLock
      └── compiled
          └── bytecode
```

That bytecode array contains the actual bytes that must be supplied when spending from the P2SH UTXO.

Keep two separate things:

- **The compiled artifact** (`single-key-lock.json`): the full compiler output, with the bytecode plus the ABI and entry points you need to build the unlocking data.
- **The raw redeem script bytes on their own:** the exact bytes the address commits to, in a plain file that does not depend on the compiler's JSON format.

Our export-redeem helper writes the second one. Each line of its file holds the contract name, a space, and the redeem script as hex:

```powershell
cargo run --release `
  --manifest-path ".\tutorial-tools\Cargo.toml" `
  --bin export-redeem -- `
  ".\contracts\single-key-lock.json" `
  ".\output\single-key-lock-redeem-script.hex"
```

(Create the output folder first if it does not exist: `mkdir output`)

The file contains a line like:

```
SingleKeyLock 76043f64dcc7876375768201419d757620<your 32-byte public key>ac697551676a68
```

If you look closely, you can find your own public key inside it: it follows the byte `20` (hex), which means "push the next 32 bytes". The `ac` after it is OP_CHECKSIG. The bytes around them are SilverScript's entry-point dispatch, which checks which entry point the spender is calling.

Do not rely exclusively on being able to recompile the original `.sil` file years later.

Compiler versions, dependencies, constructor arguments, and compilation behavior can change.

### Your essential recovery information

For this single-key contract, you need:

- **The exact redeem script:** The original compiled bytecode used to generate the address (the `.hex` backup above).
- **The private key:** The key corresponding to the public key embedded in the contract (`keys/private-key.txt`).
- **The P2SH address:** So you know where the funds were sent.
- **The network:** Testnet or simnet in this tutorial (mainnet in real use).
- **The contract information:** The source, constructor arguments, and entry-point definitions are strongly recommended.

The private key is the most sensitive item. Anyone who obtains it can potentially authorize spending from this contract.

The redeem script and private key serve different purposes. Having one does not replace having the other.

## 9. How do we spend from the P2SH address?

This tutorial stops at generating the address. Spending needs a funded UTXO, a node and a signed transaction, which is a separate tutorial. Here is what that involves.

When we eventually want to spend the funds, we need to construct a transaction that satisfies the contract.

For our single-key example, the process is:

1. Locate the UTXO containing the funds at our P2SH address.
2. Construct a transaction that spends that UTXO.
3. Determine the transaction sighash according to Kaspa’s signing rules.
4. Sign the required transaction data using the private key corresponding to the whitelisted public key.
5. Supply the signature in the format expected by the contract.
6. Include the exact redeem script in the spending input’s unlocking data.
7. Submit the transaction to the network.

The contract evaluates the supplied signature against the public key embedded in the redeem script.

If the signature is valid and the rest of the transaction satisfies the script’s requirements, the spend can succeed.

### What are we actually supplying?

For this example, the essential contract-level spending information is:

| Item | Purpose |
|---|---|
| Signature | Proves authorization from the whitelisted key |
| Redeem script | Provides the script committed to by the P2SH address |
| Spending transaction | Identifies the UTXO being spent and where funds are going |

The transaction must also satisfy normal network requirements, including valid inputs, outputs, and fees.

The exact unlocking-data layout and signature encoding depend on the compiled contract and Kaspa’s transaction and script rules. The signature must be generated for the actual spending transaction, not simply be an arbitrary signature from the correct key.

With a covenant, the script would also check that transaction's outputs, so a valid signature alone would no longer be enough: the outputs would have to follow the contract's rules too.

## 10. An important security consideration

There is an important distinction between generating a P2SH address and successfully spending from it.

Generating an address proves that we can construct the corresponding P2SH commitment.

It does not prove that our contract’s spending conditions work correctly.

Before using this approach with real funds, a separate end-to-end test must verify the actual spending process on testnet. This tutorial only demonstrates address generation; its scripts do not build, sign or submit transactions. That separate test should:

1. Generate the key pair.
2. Compile the contract with the correct public key.
3. Generate the P2SH address.
4. Send a small test amount.
5. Construct a spending transaction.
6. Sign it using the corresponding private key.
7. Supply the redeem script and required unlocking data.
8. Verify that the transaction is accepted.

We should also test a negative case: attempting to spend with a signature from a different private key.

That transaction should fail the contract’s signature requirement.

This confirms that the contract is actually enforcing the intended authorization condition.

## 11. Can we create P2SH addresses without SilverScript?

Yes.

SilverScript is not a requirement for creating a P2SH address. At the protocol level, all P2SH needs is a redeem script: a sequence of bytes the Kaspa Script engine can execute.

At the start of this tutorial we described three layers. Any of them can produce that redeem script:

- **Layer 1, opcodes by hand:** you write the bytes yourself, one opcode or data push at a time.
- **Layer 2, ScriptBuilder:** you call kaspa-txscript's ScriptBuilder from a Rust program, and it writes the bytes for you.
- **Layer 3, SilverScript:** you write a contract, and silverc compiles it to the bytes. This is what steps 6 and 7 did.

There is no fourth way. Layers 1 and 2 are the "without SilverScript" options, and both happen in Rust in this tutorial. That is why they are sometimes lumped together as "building the script in Rust".

Whichever layer you use, the rest of the process is the same:

1. Get the redeem script bytes.
2. Pass those bytes to `pay_to_script_hash_script`.
3. Encode the result as a ScriptHash address.
4. Keep the exact redeem script bytes.

### Example: a single-key lock without SilverScript

Let's build the same kind of lock as SingleKeyLock, "only the owner's signature can spend", with Layers 1 and 2.

**Layer 1, by hand.** The script needs only two instructions:

```
20                 push the next 32 bytes onto the stack (0x20 = 32)
<32-byte key>      the bytes being pushed: the owner's public key
ac                 OP_CHECKSIG: check the spender's signature against that key
```

Written out, it is 34 bytes: `20`, then your public key, then `ac`.

**Layer 2, with ScriptBuilder,** the same script is:

```rust
ScriptBuilder::new()
    .add_data(&public_key)      // writes 20 followed by the key
    .add_op(OpCheckSig)         // writes ac
```

Our demo does both and checks that they are identical:

```powershell
cargo run --release `
  --manifest-path ".\tutorial-tools\Cargo.toml" `
  --bin script-builder-demo -- `
  ".\contracts\single-key-lock-args.json" `
  testnet
```

Output (your key will differ):

```
Layer 1, written by hand:        20<your key>ac
Layer 2, built by ScriptBuilder: 20<your key>ac
identical: yes (34 bytes)
P2SH address of this script: kaspatest:p...
```

Notice that this address is NOT the same as your SingleKeyLock address, even though both locks mean "only the owner can spend". Compare the scripts:

```
Layers 1 and 2:  20<key>ac                                               (34 bytes)
SilverScript:    76043f64dcc7...7620<key>ac697551676a68                  (longer)
```

SilverScript adds code around the signature check that selects the entry point (`unlock`) the spender is calling. The bytes differ, so the hash differs, and so the address differs. The address commits to the exact bytes, not to what the script means.

The spender's unlocking data differs too. Both spends must reveal the redeem script, as every P2SH spend does. On top of that, the hand-built script needs only the signature as its unlocking argument, while the SilverScript version also expects the entry-point selector. You must supply the unlocking data in the format each script expects.

### When should you use each layer?

| Layer | Best for |
|---|---|
| 1, opcodes by hand | Tiny scripts and learning what the engine actually executes. Every byte is yours to get right, and mistakes are easy to make. |
| 2, ScriptBuilder | A Rust program that builds the script. It writes the correct push instructions for you, but you still choose every opcode. |
| 3, SilverScript | Anything more than a few opcodes. You get readable contracts, typed parameters, named entry points, compiler checks and a debugger. Covenants in particular, which must check the spending transaction's outputs, are much easier to get right here. |

All three produce redeem script bytecode, and the network cannot tell which layer you used. SilverScript is a development convenience, not a requirement imposed by P2SH itself.

## 12. What should you back up?

If you’re going to hold funds at a P2SH address, you should treat the associated contract information as important wallet recovery material.

Here is a practical checklist.

### Essential recovery information

- Exact raw redeem script bytes (`output/single-key-lock-redeem-script.hex`).
- P2SH address (`output/single-key-lock-address.txt`).
- Network identifier: testnet, simnet, or mainnet.
- Private key corresponding to the whitelisted public key (`keys/private-key.txt`).
- Public key embedded in the contract (`contracts/single-key-lock-args.json`).

### Strongly recommended additional information

- Original `.sil` source file.
- Original compiled JSON artifact.
- Constructor arguments used during compilation.
- Contract entry-point definitions and ABI.
- Exact SilverScript compiler version.
- Rust dependency versions and source revisions.
- A record of how the address was generated.
- Transaction IDs and output indexes for funded UTXOs.
- Spending instructions and a tested recovery procedure.

Never store private keys in publicly accessible repositories or shared archives. This folder's `.gitignore` keeps `keys/` out of git, but it does not protect a zip file: delete `keys/` before you share the folder.

The compiled bytecode, source code, and public contract information can generally be retained separately from the private key.

The most important thing is that losing the redeem script or private key can make recovery of funds impossible, even when you still know the P2SH address.

## 13. Security considerations

There is another detail worth considering when building more complicated or composable covenant systems.

Script byte boundaries and data-push serialization must be handled consistently.

If a contract leaves portions of a raw byte slice, signature data, or script offsets insufficiently constrained, different assumptions about byte boundaries can create opportunities for unintended behavior.

This becomes particularly important when contracts share script components, embed hashes, or rely on exact serialized data.

Some good development practices include:

- Preserve exact byte sequences.
- Validate data lengths.
- Constrain expected stack layouts.
- Avoid ambiguous serialization.
- Test malformed and boundary-length inputs.
- Verify that the compiled script matches the intended contract.
- Test both valid and invalid signatures.
- Test the actual spending transaction, not just address generation.

A successful address-generation test is not proof that the spending conditions are correct.

## Conclusion

Kaspa P2SH addresses provide a useful foundation for building custom script-based spending conditions.

You do not need SilverScript to create them. You do not need a special wallet command. You need a redeem script, the appropriate hashing and script-construction functionality, and Kaspa’s ScriptHash address encoding.

By combining rusty-kaspa, kaspa-txscript, kaspa-addresses, and a small custom Rust helper, we can bridge the gap between compiled SilverScript bytecode and usable Kaspa P2SH addresses.

More importantly, we can build a repeatable process for generating these addresses while retaining the information required to spend from them later.

The natural next step is a covenant: the same P2SH address and redeem-script workflow, but with a script that also controls where the funds can go.

**Remember:** The address is not your recovery plan. The exact redeem script and the private key required to satisfy its spending conditions are what make recovery possible.
