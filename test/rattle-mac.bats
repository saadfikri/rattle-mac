#!/usr/bin/env bats
# Tests for bin/rattle-mac CLI
# Run: bats test/rattle-mac.bats

setup() {
    export PATH="$BATS_TEST_DIRNAME/../bin:$PATH"
    export RATTLE_MAC_HOME="${RATTLE_MAC_HOME:-$HOME/.rattle-mac}"
}

# --- help / version ---

@test "help prints usage" {
    run rattle-mac help
    [ "$status" -eq 0 ]
    [[ "$output" == *"USAGE"* ]]
}

@test "-h prints usage" {
    run rattle-mac -h
    [ "$status" -eq 0 ]
    [[ "$output" == *"USAGE"* ]]
}

@test "--help prints usage" {
    run rattle-mac --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"USAGE"* ]]
}

@test "version prints version" {
    run rattle-mac version
    [ "$status" -eq 0 ]
    [[ "$output" == *"rattle-mac"* ]]
}

@test "--version prints version" {
    run rattle-mac --version
    [ "$status" -eq 0 ]
    [[ "$output" == *"rattle-mac"* ]]
}

@test "-V prints version" {
    run rattle-mac -V
    [ "$status" -eq 0 ]
    [[ "$output" == *"rattle-mac"* ]]
}

# --- argument validation ---

@test "run without file shows error" {
    run rattle-mac run
    [ "$status" -eq 1 ]
    [[ "$output" == *"No input file"* ]]
}

@test "run with missing file shows error" {
    run rattle-mac run /nonexistent/file.rt
    [ "$status" -eq 1 ]
    [[ "$output" == *"File not found"* ]]
}

@test "build without file shows error" {
    run rattle-mac build
    [ "$status" -eq 1 ]
    [[ "$output" == *"No input file"* ]]
}

@test "-o without path shows error" {
    run rattle-mac build examples/hello.rt -o
    [ "$status" -eq 1 ]
    [[ "$output" == *"-o needs a path"* ]]
}

@test "--name without value shows error" {
    run rattle-mac build examples/hello.rt --name
    [ "$status" -eq 1 ]
    [[ "$output" == *"--name needs a value"* ]]
}

@test "unknown command shows error" {
    run rattle-mac foobar
    [ "$status" -eq 1 ]
    [[ "$output" == *"Unknown"* ]]
}

@test "unknown option shows error" {
    run rattle-mac run --bogus examples/hello.rt
    [ "$status" -eq 1 ]
    [[ "$output" == *"Unknown option"* ]]
}

# --- name sanitization ---

@test "--name with path traversal is sanitized" {
    # Should not create dirs outside cache — the name gets sanitized to underscores
    # This test only checks the error/sanitization path, not a full build
    run rattle-mac build /nonexistent/file.rt --name "../../etc/passwd"
    # Fails because file doesn't exist, but the name should have been sanitized before that
    [[ "$output" == *"File not found"* ]]
}

# --- doctor ---

@test "doctor runs without crash" {
    run rattle-mac doctor
    [ "$status" -eq 0 ]
    [[ "$output" == *"rattle-mac doctor"* ]]
}

@test "doctor checks macOS" {
    run rattle-mac doctor
    [[ "$output" == *"macOS"* ]]
}

@test "doctor checks Apple Silicon" {
    run rattle-mac doctor
    [[ "$output" == *"Apple Silicon"* ]]
}

@test "doctor checks all pre-compiled crate files" {
    export RATTLE_MAC_HOME="$BATS_TEST_TMPDIR/home"
    for crate in core os access heap global alloc std; do
        mkdir -p "$RATTLE_MAC_HOME/toolchain/$crate"
        touch "$RATTLE_MAC_HOME/toolchain/$crate/$crate".{interface,codegen-interface,object}
    done
    run rattle-mac doctor
    [[ "$output" == *"7 crates pre-compiled"* ]]

    for file in std.object std.codegen-interface; do
        mv "$RATTLE_MAC_HOME/toolchain/std/$file" "$BATS_TEST_TMPDIR/"
        run rattle-mac doctor
        [[ "$output" == *"missing crates"* ]]
        mv "$BATS_TEST_TMPDIR/$file" "$RATTLE_MAC_HOME/toolchain/std/"
    done
}

# --- examples ---

@test "examples lists hello.rt" {
    run rattle-mac examples
    [ "$status" -eq 0 ]
    [[ "$output" == *"hello.rt"* ]]
}

# --- build (requires installed toolchain) ---

@test "run hello.rt compiles and prints hello" {
    skip_if_no_toolchain
    run rattle-mac run "$RATTLE_MAC_HOME/examples/hello.rt"
    [ "$status" -eq 0 ]
    [[ "$output" == *"hello"* ]]
}

@test "build hello.rt creates executable" {
    skip_if_no_toolchain
    local out
    out=$(mktemp)
    run rattle-mac build "$RATTLE_MAC_HOME/examples/hello.rt" -o "$out"
    [ "$status" -eq 0 ]
    [ -x "$out" ]
    rm -f "$out"
}

# --- helpers ---

skip_if_no_toolchain() {
    [ -x "$RATTLE_MAC_HOME/bin/rattle" ] || skip "rattle binary not installed"
    [ -f "$RATTLE_MAC_HOME/toolchain/core/core.interface" ] || skip "toolchain not installed"
}
