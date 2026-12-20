@echo off
rem Runs the whole P2SH tutorial (steps 6-11) in one go.
rem   run-tutorial-windows.cmd [testnet|mainnet|simnet]     (default: testnet)
rem Results go to the "output" folder; your test private key goes to "keys".
setlocal
cd /d "%~dp0"
set NET=%1
if "%NET%"=="" set NET=testnet
if not "%NET%"=="testnet" if not "%NET%"=="mainnet" if not "%NET%"=="simnet" (
  echo Unknown network: %NET% ^(use testnet, mainnet or simnet^)
  exit /b 1
)

echo === Getting the official Kaspa sources (only the first time) ===
call :source rusty-kaspa-master https://github.com/kaspanet/rusty-kaspa v2.1.0 || exit /b 1
call :source silverscript-master https://github.com/kaspanet/silverscript v1.0.2 || exit /b 1
call :verify rusty-kaspa-master v2.1.0
call :verify silverscript-master v1.0.2
if not exist output mkdir output
if not exist keys mkdir keys

echo === Step 6: compile HelloLock and make its P2SH address ===
cargo run --release -q --manifest-path ".\silverscript-master\Cargo.toml" -p silverscript-lang --bin silverc -- ".\contracts\hello-lock.sil" --constructor-args ".\contracts\hello-lock-args.json" -o ".\contracts\hello-lock.json" || exit /b 1
cargo run --release -q --manifest-path ".\p2sh-addr\Cargo.toml" -- ".\contracts\hello-lock.json" %NET% > ".\output\hello-lock-address.txt" || exit /b 1
type ".\output\hello-lock-address.txt"

echo === Step 7: make a key pair, compile SingleKeyLock, make its P2SH address ===
if exist ".\keys\private-key.txt" (
  echo Using the existing key in keys\private-key.txt
) else (
  cargo run --release -q --manifest-path ".\tutorial-tools\Cargo.toml" --bin keygen -- ".\keys\private-key.txt" ".\contracts\single-key-lock-args.json" || exit /b 1
)
cargo run --release -q --manifest-path ".\silverscript-master\Cargo.toml" -p silverscript-lang --bin silverc -- ".\contracts\single-key-lock.sil" --constructor-args ".\contracts\single-key-lock-args.json" -o ".\contracts\single-key-lock.json" || exit /b 1
cargo run --release -q --manifest-path ".\p2sh-addr\Cargo.toml" -- ".\contracts\single-key-lock.json" %NET% > ".\output\single-key-lock-address.txt" || exit /b 1
type ".\output\single-key-lock-address.txt"

echo === Step 8: back up the exact redeem scripts ===
cargo run --release -q --manifest-path ".\tutorial-tools\Cargo.toml" --bin export-redeem -- ".\contracts\hello-lock.json" ".\output\hello-lock-redeem-script.hex" || exit /b 1
cargo run --release -q --manifest-path ".\tutorial-tools\Cargo.toml" --bin export-redeem -- ".\contracts\single-key-lock.json" ".\output\single-key-lock-redeem-script.hex" || exit /b 1

echo === Step 11: the same kind of lock built without SilverScript ===
cargo run --release -q --manifest-path ".\tutorial-tools\Cargo.toml" --bin script-builder-demo -- ".\contracts\single-key-lock-args.json" %NET% > ".\output\script-builder-demo.txt" || exit /b 1
type ".\output\script-builder-demo.txt"

echo.
echo Done. Your addresses and backups are in the "output" folder.
echo Your private key is in keys\private-key.txt: keep it secret.
exit /b 0

rem :source <folder> <official repository> <branch or tag>
rem Uses the folder if it is here; else links the copy next to this tutorial
rem folder if there is one; else downloads the official repository.
:source
if exist "%~1\Cargo.toml" exit /b 0
if exist "..\%~1\Cargo.toml" (
  mklink /J "%~1" "..\%~1" >nul || exit /b 1
  echo Linked ..\%~1
  exit /b 0
)
git clone --depth 1 --branch %3 %2 "%~1" || exit /b 1
rem A fresh rusty-kaspa clone pins crates by its own lockfile (some are yanked
rem from crates.io since), so the helpers start from that lockfile.
if "%~1"=="rusty-kaspa-master" (
  copy /y "rusty-kaspa-master\Cargo.lock" "p2sh-addr\Cargo.lock" >nul || exit /b 1
  copy /y "rusty-kaspa-master\Cargo.lock" "tutorial-tools\Cargo.lock" >nul || exit /b 1
)
if "%~1"=="silverscript-master" cargo update --manifest-path ".\silverscript-master\Cargo.toml" -p kaspa-hashes --precise 2.1.1 || exit /b 1
exit /b 0

rem :verify <folder> <tested tag>
rem Warns when the folder is not a git checkout of the tag this tutorial was tested with.
:verify
set "TAG="
for /f %%t in ('git -C "%~1" describe --tags --exact-match 2^>nul') do set "TAG=%%t"
if "%TAG%"=="%~2" exit /b 0
echo WARNING: %~1 is not a git checkout of the tested tag %~2. It will still be used, but results may differ from the tutorial.
exit /b 0
