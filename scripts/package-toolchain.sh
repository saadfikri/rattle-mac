#!/bin/bash
set -euo pipefail

# Package the pre-compiled stdlib + shim into a release archive.
# Run this AFTER a successful build.sh run (which populates ~/Library/Caches/rattle-mac/).

OUT="${1:-rattle-mac-toolchain.tar.gz}"

store_dir=$(ls -d "$HOME/Library/Caches/rattle-mac/store-"*/ 2>/dev/null | head -1)
[ -n "$store_dir" ] || { echo "error: no rattle-mac cache found. Run a build first." >&2; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

echo "Packaging toolchain from $store_dir"

# Copy stdlib artefacts
for crate in core os access heap global alloc std; do
    crate_dir=$(ls -d "${store_dir}crates/$crate/"*/ 2>/dev/null | head -1)
    [ -n "$crate_dir" ] || { echo "error: missing crate $crate" >&2; exit 1; }
    mkdir -p "$tmp/toolchain/$crate"
    cp "${crate_dir}${crate}.interface" "$tmp/toolchain/$crate/"
    cp "${crate_dir}${crate}.codegen-interface" "$tmp/toolchain/$crate/"
    cp "${crate_dir}${crate}.object" "$tmp/toolchain/$crate/"
    echo "  $crate: $(du -sh "$tmp/toolchain/$crate" | cut -f1)"
done

# Copy shim
shim_dir=$(ls -d "${store_dir}mac-"*/ 2>/dev/null | head -1)
[ -n "$shim_dir" ] || { echo "error: missing shim" >&2; exit 1; }
mkdir -p "$tmp/shim"
cp "${shim_dir}shim.o" "$tmp/shim/"
cp "${shim_dir}threads.o" "$tmp/shim/"

echo ""
echo "Total: $(du -sh "$tmp" | cut -f1)"

# Create archive
tar -C "$tmp" -czf "$OUT" toolchain shim
echo "Wrote $OUT ($(du -h "$OUT" | cut -f1))"

# SHA256
shasum -a 256 "$OUT" > "${OUT%.tar.gz}.sha256"
echo "SHA256: $(cat "${OUT%.tar.gz}.sha256")"
