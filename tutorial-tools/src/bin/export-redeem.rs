//! export-redeem <compiled-contract.json> <output-file>
//!
//! Writes each contract's exact redeem script (its compiled bytecode) as hex,
//! one line per contract: "<ContractName> <hex>". This is the backup that
//! step 8 asks for, independent of the compiler and of the JSON format.

use serde::Deserialize;
use std::collections::BTreeMap;
use tutorial_tools::to_hex;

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

fn main() -> Result<(), String> {
    let args: Vec<String> = std::env::args().collect();
    if args.len() != 3 {
        return Err("usage: export-redeem <compiled-contract.json> <output-file>".into());
    }
    let raw = std::fs::read_to_string(&args[1]).map_err(|e| format!("cannot read {}: {e}", args[1]))?;
    let artifact: Artifact = serde_json::from_str(&raw).map_err(|e| format!("cannot parse {}: {e}", args[1]))?;
    let lines: String = artifact
        .contracts
        .iter()
        .map(|(name, entry)| format!("{name} {}\n", to_hex(&entry.compiled.bytecode)))
        .collect();
    std::fs::write(&args[2], &lines).map_err(|e| e.to_string())?;
    print!("{lines}");
    Ok(())
}
