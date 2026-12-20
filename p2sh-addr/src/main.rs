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
