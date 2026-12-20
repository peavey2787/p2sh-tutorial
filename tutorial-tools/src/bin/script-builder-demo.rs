//! script-builder-demo <public-key-hex | constructor-args-file> <testnet|mainnet|simnet>
//!
//! Step 11: a redeem script built WITHOUT SilverScript, in two ways.
//!   Layer 1 (opcodes by hand): we write the bytes ourselves:
//!       0x20            "push the next 32 bytes"
//!       <32-byte key>   the whitelisted public key
//!       0xac            OP_CHECKSIG
//!   Layer 2 (ScriptBuilder): we ask kaspa-txscript's ScriptBuilder for the
//!       same thing: add_data(key), then add_op(OpCheckSig).
//! Both must give identical bytes, and therefore the same P2SH address.
//! Spending it needs only a signature in the unlocking data.

use kaspa_addresses::Prefix;
use kaspa_txscript::opcodes::codes::OpCheckSig;
use kaspa_txscript::script_builder::ScriptBuilder;
use kaspa_txscript::{extract_script_pub_key_address, pay_to_script_hash_script};
use tutorial_tools::{from_hex, public_key_from_args, to_hex};

fn main() -> Result<(), String> {
    let args: Vec<String> = std::env::args().collect();
    if args.len() != 3 {
        return Err("usage: script-builder-demo <public-key-hex | constructor-args-file> <testnet|mainnet|simnet>".into());
    }
    let (arg, prefix) = (&args[1], network(&args[2])?);
    let key = if std::path::Path::new(arg).exists() { public_key_from_args(arg)? } else { from_hex(arg)? };
    if key.len() != 32 {
        return Err(format!("expected a 32-byte public key, found {} bytes", key.len()));
    }

    let mut by_hand = vec![0x20];
    by_hand.extend_from_slice(&key);
    by_hand.push(0xac);

    let with_builder = ScriptBuilder::new()
        .add_data(&key)
        .and_then(|b| b.add_op(OpCheckSig))
        .map_err(|e| e.to_string())?
        .drain();

    println!("Layer 1, written by hand:     {}", to_hex(&by_hand));
    println!("Layer 2, built by ScriptBuilder: {}", to_hex(&with_builder));
    if by_hand != with_builder {
        return Err("the two scripts differ".into());
    }
    println!("identical: yes ({} bytes)", by_hand.len());
    let address = extract_script_pub_key_address(&pay_to_script_hash_script(&by_hand), prefix).map_err(|e| e.to_string())?;
    println!("P2SH address of this script: {address}");
    Ok(())
}

fn network(name: &str) -> Result<Prefix, String> {
    match name {
        "testnet" => Ok(Prefix::Testnet),
        "mainnet" => Ok(Prefix::Mainnet),
        "simnet" => Ok(Prefix::Simnet),
        other => Err(format!("unsupported network: {other} (use testnet, mainnet or simnet)")),
    }
}
