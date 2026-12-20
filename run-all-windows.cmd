@echo off
rem Full validation: runs the whole tutorial, then lints both Rust crates
rem with every warning treated as an error.
setlocal
cd /d "%~dp0"
call "%~dp0run-tutorial-windows.cmd" testnet || exit /b 1
for %%c in (p2sh-addr tutorial-tools) do (
  echo === clippy: %%c ===
  cargo clippy -q --manifest-path "%%c\Cargo.toml" --all-targets -- -D warnings || exit /b 1
)
echo All validation passed.
exit /b 0
