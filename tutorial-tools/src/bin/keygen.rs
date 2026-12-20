//! keygen <private-key-file> <constructor-args-file>
//!
//! Creates a new random key pair for the SingleKeyLock example.
//!
//! - The private key (secret) is written as hex to `<private-key-file>`.
//! - The public key is written as the contract's constructor argument to
//!   `<constructor-args-file>`, in the format silverc's `--constructor-args` expects.
//!
//! An existing private-key file is never overwritten: it may guard funds.
//! If the key will guard real funds, store the private-key file like a wallet seed.

use secp256k1::{Keypair, Secp256k1};
use tutorial_tools::to_hex;

fn main() -> Result<(), String> {
    let args: Vec<String> = std::env::args().collect();
    if args.len() != 3 {
        return Err("usage: keygen <private-key-file> <constructor-args-file>".into());
    }
    let (key_path, args_path) = (&args[1], &args[2]);
    if std::path::Path::new(key_path).exists() {
        return Err(format!("{key_path} already exists; refusing to overwrite a private key"));
    }
    let keypair = Keypair::new(&Secp256k1::new(), &mut secp256k1::rand::thread_rng());
    let public_key = keypair.x_only_public_key().0.serialize();

    std::fs::write(key_path, to_hex(&keypair.secret_bytes()) + "\n").map_err(|e| e.to_string())?;
    let constructor_args = serde_json::json!([{ "kind": "bytes", "value": public_key.to_vec() }]);
    let text = serde_json::to_string_pretty(&constructor_args).map_err(|e| e.to_string())?;
    std::fs::write(args_path, text + "\n").map_err(|e| e.to_string())?;

    println!("public key:  {}", to_hex(&public_key));
    println!("private key: saved to {key_path} (keep it secret, never share or publish it)");
    println!("constructor arguments: saved to {args_path}");
    Ok(())
}
