# rattle-mac

[![License](https://img.shields.io/github/license/saadfikri/rattle-mac)](LICENSE)
[![macOS](https://img.shields.io/badge/macOS-13%2B-000000?logo=apple)](https://github.com/saadfikri/rattle-mac)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-M1%20%7C%20M2%20%7C%20M3%20%7C%20M4-333333)](https://github.com/saadfikri/rattle-mac)
[![CI](https://img.shields.io/github/actions/workflow/status/saadfikri/rattle-mac/lint.yml?label=CI)](https://github.com/saadfikri/rattle-mac/actions)

Run [Anthropic's Rattle](https://github.com/anthropics/rattle) on macOS Apple Silicon.
Native ARM64. Pre-compiled stdlib. 1-second builds.

Rattle is a Rust-like, dependently-typed language with formal verification.
It officially runs on x86-64 Linux only. This tool brings it to the Mac.

## Build times

| Scenario | rattleup (x86 Linux) | rattle-mac |
|----------|---------------------|------------|
| First build (no cache) | 4-6 hours bootstrap | **2.6s** (stdlib pre-compiled) |
| Subsequent builds | ~13s via selfbuild.py | **1.1s** direct pipeline |
| Install size | 3.7 GB | **140 MB** |

rattle-mac ships a pre-compiled standard library (7 crates, 27 MB). No Python.
No Bazel. No selfbuild.py. Four `rattle` calls and one `cc` invocation.

## Requirements

- macOS 13+ (Ventura or later)
- Apple Silicon (M1/M2/M3/M4)
- Xcode Command Line Tools (`xcode-select --install`)

## Install

### Homebrew (recommended)

```sh
brew install saadfikri/tap/rattle-mac
```

### Script

```sh
curl -fsSL https://raw.githubusercontent.com/saadfikri/rattle-mac/main/install.sh | bash
export PATH="$HOME/.rattle-mac/bin:$PATH"
```

## Quick start

```sh
rattle-mac doctor                              # check your system
rattle-mac run ~/.rattle-mac/examples/hello.rt  # compile & run
```

Write a program:

```rust
fn main() -> u8 {
    println!("hello from rattle");
    0
}
```

```sh
rattle-mac run hello.rt            # compile + run in ~1s
rattle-mac build hello.rt -o hello # compile only
```

## How it works

```
your_program.rt
     |
     v
rattle interface    (0.1s)  -- type checking
rattle object       (0.1s)  -- ARM64 machine code (--baseline)
rattle link         (0.9s)  -- merge with pre-compiled stdlib objects
cc -arch arm64      (0.04s) -- link with libSystem via Darwin shim
     |
     v
native ARM64 Mach-O executable
```

The standard library is compiled once and shipped as `.interface` + `.codegen-interface` +
`.object` files for all 7 crates (core, os, access, heap, global, alloc, std). User programs
link against these artefacts directly -- no rebuild needed.

Programs use a [Linux-over-libSystem shim](https://github.com/punnerud/rattle/blob/arm64-macos/rattle/compiler/backend/runtime/darwin/shim.c)
(2,496 lines of C) that maps Linux system calls to macOS equivalents.

## Commands

```
rattle-mac run <file.rt>            Compile and run (~1.1s)
rattle-mac build <file.rt> -o OUT   Compile only
rattle-mac doctor                   System check
rattle-mac version                  Show versions
rattle-mac examples                 List examples
rattle-mac help                     Usage
```

## What's inside

```
~/.rattle-mac/
├── bin/
│   ├── rattle          ARM64 compiler (punnerud/rattle, 109 MB)
│   └── rattle-mac      CLI wrapper (bash)
├── toolchain/          Pre-compiled standard library (27 MB)
│   ├── core/           .interface + .codegen-interface + .object
│   ├── os/
│   ├── access/
│   ├── heap/
│   ├── global/
│   ├── alloc/
│   └── std/
├── shim/               Darwin runtime (shim.o + threads.o)
├── cache/              Build artefacts
└── examples/
```

## Limitations

- **No -O3 optimization.** The O3 and quick code generators emit x86-64 only. All builds use `--baseline`.
- **No `--proved` mode.** Formal verification proofs cover x86-64 instructions only. The ARM64 backend is tested, not proved.
- **No `extern "Rust"` support.** For programs that call Rust crates through FFI, use the full [build.sh](https://github.com/punnerud/rattle/blob/arm64-macos/rattle/tools/rattle-mac/build.sh) pipeline.
- **Linux syscall shim.** `std` makes Linux system calls answered by a C shim over libSystem. Some calls (mmap, io_uring) are not yet implemented.
- **Research preview.** Rattle itself is not maintained or security-audited by Anthropic.

## Testing

```sh
bats test/rattle-mac.bats
```

## Contributing

Bug reports and pull requests are welcome. See [Issues](https://github.com/saadfikri/rattle-mac/issues).

## Credits

- [Anthropic](https://github.com/anthropics/rattle) -- Rattle language (Apache 2.0)
- [punnerud](https://github.com/punnerud/rattle) -- ARM64 macOS port
- [mikamika06](https://github.com/mikamika06/rattleup) -- rattleup installer (Linux)

## License

Apache 2.0.

---

**Disclaimer:** This project is not affiliated with or endorsed by Anthropic. Rattle is developed by Anthropic; rattle-mac is an independent community tool.
