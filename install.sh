#!/bin/bash
set -euo pipefail

# rattle-mac installer
# One-line install: curl -fsSL https://raw.githubusercontent.com/saadfikri/rattle-mac/main/install.sh | bash

readonly VERSION="0.1.0"
readonly RATTLE_MAC_HOME="${RATTLE_MAC_HOME:-$HOME/.rattle-mac}"

# punnerud/rattle ARM64 binary
readonly RATTLE_TAG="rattle-native-aarch64-macos-2026-12-19"
readonly RATTLE_REPO="punnerud/rattle"
readonly RATTLE_BINARY="rattle-aarch64-macos"
readonly RATTLE_URL="https://github.com/$RATTLE_REPO/releases/download/$RATTLE_TAG/$RATTLE_BINARY"
readonly RATTLE_SHA256_URL="https://github.com/$RATTLE_REPO/releases/download/$RATTLE_TAG/SHA256SUMS"

# rattle-mac toolchain (pre-compiled stdlib + shim)
readonly TOOLCHAIN_REPO="saadfikri/rattle-mac"
readonly TOOLCHAIN_TAG="v$VERSION"
readonly TOOLCHAIN_URL="https://github.com/$TOOLCHAIN_REPO/releases/download/$TOOLCHAIN_TAG/rattle-mac-toolchain.tar.gz"
readonly TOOLCHAIN_SHA256_URL="https://github.com/$TOOLCHAIN_REPO/releases/download/$TOOLCHAIN_TAG/SHA256SUMS"

# CLI
readonly CLI_BASE_URL="https://raw.githubusercontent.com/$TOOLCHAIN_REPO/main"

say() { printf '%s\n' "$*"; }
err() { printf '\033[0;31merror\033[0m: %s\n' "$*" >&2; }
die() { err "$*"; exit 1; }
ok()  { printf '  \033[0;32mOK\033[0m  %s\n' "$*"; }

sha256() { shasum -a 256 "$1" | cut -d ' ' -f 1; }

# --- Pre-flight ---

say ""
say "  \033[1mrattle-mac $VERSION\033[0m installer"
say "  Rattle on macOS Apple Silicon. 1-second builds."
say ""

[ "$(uname -s)" = "Darwin" ]  || die "macOS only. Detected: $(uname -s)"
[ "$(uname -m)" = "arm64" ]   || die "Apple Silicon only. Detected: $(uname -m)"

ver=$(sw_vers -productVersion 2>/dev/null || echo "0")
major="${ver%%.*}"
[ "$major" -ge 13 ] 2>/dev/null || die "macOS 13+ required. Detected: $ver"

command -v curl  >/dev/null 2>&1 || die "curl required"
command -v tar   >/dev/null 2>&1 || die "tar required"
command -v cc    >/dev/null 2>&1 || die "Xcode CLT required: xcode-select --install"

free_mb=$(df -m "$HOME" | awk 'NR==2{print $4}')
[ "$free_mb" -gt 300 ] 2>/dev/null || die "Need 300 MB free. Available: ${free_mb} MB"

# --- Setup ---

mkdir -p -m 0755 "$RATTLE_MAC_HOME"
mkdir -p -m 0755 "$RATTLE_MAC_HOME"/{bin,toolchain,shim,examples}
mkdir -p -m 0700 "$RATTLE_MAC_HOME"/cache
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM

# --- 1. Rattle compiler ---

say "[1/4] Downloading Rattle ARM64 compiler (~109 MB)"
if [ -x "$RATTLE_MAC_HOME/bin/rattle" ]; then
    say "       Already installed, skipping (delete ~/.rattle-mac/bin/rattle to re-download)"
else
    curl -fSL --retry 3 --progress-bar -o "$tmp/$RATTLE_BINARY" "$RATTLE_URL"

    if curl -fsSL --retry 3 -o "$tmp/rattle-SHA256SUMS" "$RATTLE_SHA256_URL" 2>/dev/null; then
        wanted=$(awk -v f="$RATTLE_BINARY" '$2==f || $2=="*"f {print $1}' "$tmp/rattle-SHA256SUMS")
        got=$(sha256 "$tmp/$RATTLE_BINARY")
        if [ -n "$wanted" ] && [ "$wanted" != "$got" ]; then
            die "SHA256 mismatch for $RATTLE_BINARY (expected: ${wanted:0:16}..., got: ${got:0:16}...)"
        fi
        ok "sha256 verified"
    else
        printf '  \033[1;33mWARN\033[0m  SHA256SUMS not available — skipping verification\n'
    fi

    chmod +x "$tmp/$RATTLE_BINARY"
    xattr -dr com.apple.quarantine "$tmp/$RATTLE_BINARY" 2>/dev/null || true
    mv "$tmp/$RATTLE_BINARY" "$RATTLE_MAC_HOME/bin/rattle"
fi

# --- 2. Pre-compiled toolchain ---

say "[2/4] Downloading pre-compiled standard library (~27 MB)"
if [ -f "$RATTLE_MAC_HOME/toolchain/core/core.interface" ]; then
    say "       Already installed, skipping"
else
    if curl -fSL --retry 3 --progress-bar -o "$tmp/toolchain.tar.gz" "$TOOLCHAIN_URL" 2>/dev/null; then
        tar -C "$RATTLE_MAC_HOME" -xzf "$tmp/toolchain.tar.gz"
        ok "toolchain installed"
    else
        say "       Toolchain release not found. Building from source (first time only, ~2 min)..."
        say "       This requires the punnerud/rattle source tree."

        if [ ! -d "$tmp/rattle-src" ]; then
            git clone --depth 1 --branch arm64-macos https://github.com/punnerud/rattle.git "$tmp/rattle-src" 2>&1 | tail -1
        fi

        export RATTLE_BIN="$RATTLE_MAC_HOME/bin/rattle"
        cat > "$tmp/bootstrap.crates" << 'CRATES'
bootstrap /dev/null std
CRATES
        # Build stdlib using build.sh to populate the cache
        cd "$tmp/rattle-src/rattle"
        cat > "$tmp/dummy.rt" << 'RT'
fn main() -> u8 { 0 }
RT
        cat > "$tmp/dummy.crates" << CRATES
dummy $tmp/dummy.rt std
CRATES
        bash tools/rattle-mac/build.sh "$tmp/dummy.crates" -o "$tmp/dummy-out" --jobs 4 2>&1 | tail -5

        # Copy cached artefacts to toolchain
        store_dir=$(ls -d "$HOME/Library/Caches/rattle-mac/store-"*/ 2>/dev/null | head -1)
        if [ -n "$store_dir" ] && [ -d "${store_dir}crates" ]; then
            for crate in core os access heap global alloc std; do
                crate_dir=$(ls -d "${store_dir}crates/$crate/"*/ 2>/dev/null | head -1)
                if [ -n "$crate_dir" ]; then
                    mkdir -p "$RATTLE_MAC_HOME/toolchain/$crate"
                    cp "$crate_dir"* "$RATTLE_MAC_HOME/toolchain/$crate/"
                fi
            done
            # Copy shim
            shim_dir=$(ls -d "${store_dir}mac-"*/ 2>/dev/null | head -1)
            if [ -n "$shim_dir" ]; then
                cp "$shim_dir"*.o "$RATTLE_MAC_HOME/shim/"
            fi
            ok "toolchain built from source"
        else
            die "Could not find build cache after stdlib build"
        fi
    fi
fi

# --- 3. CLI + examples ---

say "[3/4] Installing CLI and examples"
if ! curl -fsSL --retry 3 -o "$RATTLE_MAC_HOME/bin/rattle-mac" "$CLI_BASE_URL/bin/rattle-mac" 2>/dev/null; then
    if ! cp "$(dirname -- "$0")/bin/rattle-mac" "$RATTLE_MAC_HOME/bin/rattle-mac" 2>/dev/null; then
        die "Failed to download rattle-mac CLI. Check your network or run from the git checkout."
    fi
fi
chmod +x "$RATTLE_MAC_HOME/bin/rattle-mac"

for f in hello.rt; do
    curl -fsSL --retry 3 -o "$RATTLE_MAC_HOME/examples/$f" "$CLI_BASE_URL/examples/$f" 2>/dev/null || true
done
mkdir -p "$RATTLE_MAC_HOME/examples/width/src"
curl -fsSL --retry 3 -o "$RATTLE_MAC_HOME/examples/width/src/main.rt" "$CLI_BASE_URL/examples/width/src/main.rt" 2>/dev/null || true

# --- 4. Metadata ---

say "[4/4] Finalizing"
cat > "$RATTLE_MAC_HOME/VERSION" << EOF
rattle-mac $VERSION
rattle: $RATTLE_TAG
installed: $(date -u +%Y-%m-%dT%H:%M:%SZ)
host: $(sysctl -n machdep.cpu.brand_string 2>/dev/null || echo unknown)
EOF

# Verify
"$RATTLE_MAC_HOME/bin/rattle" --help >/dev/null 2>&1 || die "rattle binary failed"
ok "rattle binary works"

say ""
say "  ========================================"
say "  \033[1m\033[0;32mrattle-mac installed\033[0m"
say "  ========================================"
say ""
say "  Add to PATH (put in ~/.zshrc):"
say ""
say "    export PATH=\"$RATTLE_MAC_HOME/bin:\$PATH\""
say ""
say "  Then:"
say ""
say "    rattle-mac doctor"
say "    rattle-mac run ~/.rattle-mac/examples/hello.rt"
say ""
say "  Build time: ~1.2 seconds."
say ""
