//! Small shared helpers for the tutorial tools.

/// Lower-case hexadecimal text for `bytes`.
pub fn to_hex(bytes: &[u8]) -> String {
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

/// Bytes from hexadecimal text (an optional "0x" prefix is allowed).
pub fn from_hex(text: &str) -> Result<Vec<u8>, String> {
    let text = text.trim().trim_start_matches("0x");
    if !text.len().is_multiple_of(2) {
        return Err("hex text must have an even number of digits".into());
    }
    (0..text.len())
        .step_by(2)
        .map(|i| u8::from_str_radix(&text[i..i + 2], 16).map_err(|e| format!("not hex: {e}")))
        .collect()
}

/// The 32-byte public key stored in a constructor-argument file written by `keygen`.
pub fn public_key_from_args(path: &str) -> Result<Vec<u8>, String> {
    let raw = std::fs::read_to_string(path).map_err(|e| format!("cannot read {path}: {e}"))?;
    let args: serde_json::Value = serde_json::from_str(&raw).map_err(|e| format!("{path} is not JSON: {e}"))?;
    let bytes = args[0]["value"]
        .as_array()
        .ok_or(format!("{path} has no byte list"))?
        .iter()
        .map(|v| v.as_u64().filter(|b| *b <= 255).map(|b| b as u8).ok_or("not a byte".to_string()))
        .collect::<Result<Vec<u8>, String>>()?;
    if bytes.len() != 32 {
        return Err(format!("expected a 32-byte public key, found {} bytes", bytes.len()));
    }
    Ok(bytes)
}
