# rattle-mac

[![License](https://img.shields.io/github/license/saadfikri/rattle-mac)](LICENSE)
[![CI](https://img.shields.io/github/actions/workflow/status/saadfikri/rattle-mac/lint.yml?label=CI)](https://github.com/saadfikri/rattle-mac/actions)

Write and run [Rattle](https://github.com/rattle-foundation/rattle) on a Mac with Apple silicon: a compiler that starts in one command, a VS Code extension and a language server.

Rattle is a Rust-like language whose functions can state contracts, and a proof assistant checks them. **rattle-mac compiles and runs programs. It doesn't check proofs**: a program with a wrong contract runs all the same.

| You want to | Take |
|---|---|
| run a `.rt` file on your Mac now | [`rattle-mac`](#install), on this page |
| write Rattle in VS Code | [the extension](#vs-code) |
| use Neovim or another editor | [the language server](#the-language-server) |
| prove your code, or use the newest compiler | [the Rattle Foundation's releases](https://github.com/rattle-foundation/rattle/releases), for Linux and Windows. [#787](https://github.com/rattle-foundation/rattle/issues/787) follows their package for the Mac |

## Install

You need a Mac with Apple silicon, macOS 13 or later (tried on 15.3 and 26.2), and Apple's command line tools (`xcode-select --install`).

```sh
brew install saadfikri/tap/rattle-mac
```

Or without Homebrew:

```sh
curl -fsSL https://raw.githubusercontent.com/saadfikri/rattle-mac/main/install.sh | bash
export PATH="$HOME/.rattle-mac/bin:$PATH"
```

`rattle-mac doctor` says whether something is missing.

## Your first program

Put this into `hello.rt`:

```rust
fn main() -> u8 {
    println!("hello from rattle");
    0
}
```

```sh
rattle-mac run hello.rt              # compile and run
rattle-mac build hello.rt -o hello   # compile only
```

```
=> Built hello in 1.0s -> /Users/you/.cache/rattle-mac/hello
hello from rattle
```

A mistake is shown at its place:

```
error: expected `u8`, found `&str`
 --> bad.rt:1:31
  |
1 | fn main() -> u8 { let x: u8 = "a"; 0 }
  |                               ^^^
```

## How fast it is

`hello.rt`, from the source to a signed program:

| | First build | Next builds |
|---|---|---|
| Apple M1 Pro, macOS 26.2 | 2.5 s | 1.0 s |
| Apple M4 Pro, macOS 15.3.1 | 1.5 s | 0.6 s |

It's this fast because the standard library comes compiled. The whole installation takes about 140 MB.

## VS Code

Install [Rattle](https://marketplace.visualstudio.com/items?itemName=saadfikri.rattle-mac) from the Marketplace, or:

```sh
code --install-extension saadfikri.rattle-mac
```

It colors `.rt` and `.antt` files, checks a file when you save it, and has Run and Build buttons above `main`. Its source is in [rattle-vscode](https://github.com/saadfikri/rattle-vscode).

The Rattle Foundation has [an extension of its own](https://github.com/rattle-foundation/vscode-rattle), which shows open proof goals too. We are bringing the two together there. Until then, install only one of them.

## The language server

[rattle-lsp](https://github.com/saadfikri/rattle-lsp) gives an editor completion, hover, go to definition, references, rename, an outline and more. It needs Python 3.11 or later:

```sh
pipx install rattle-lsp
```

In VS Code, turn on `rattle-mac.lsp.enabled`. For Neovim, see [its page](https://github.com/saadfikri/rattle-lsp#neovim-nvim-lspconfig). It doesn't show the compiler's errors yet.

## Commands

```
rattle-mac run FILE.rt            compile and run
rattle-mac build FILE.rt -o OUT   compile only
rattle-mac doctor                 check this Mac
rattle-mac version                show the version
rattle-mac help                   show the options
```

## How it works

1. `rattle interface` and `rattle object` check the types and write ARM64 machine code.
2. `rattle link` joins it with the compiled standard library: `core`, `os`, `access`, `heap`, `global`, `alloc` and `std`.
3. `cc` links the program, and `codesign` signs it on your Mac.

Rattle's standard library makes Linux system calls. [A layer in C](https://github.com/punnerud/rattle/blob/arm64-macos/rattle/compiler/backend/runtime/darwin/shim.c) answers them with macOS's own.

## What it can't do

- **Prove.** Every build is `--unproved`.
- **Optimize.** Programs are built with `--baseline`, without `-O3`.
- **The newest Rattle.** The compiler is a port of 19 December 2026, older than the Foundation's previews.
- **Every Linux call.** Some have no answer on the Mac yet.
- **Packages.** A program is one crate and the standard library. It can have several files, with `mod`.

Before macOS 26, the linker warns that `shim.o` "was built for newer 'macOS' version". The program runs all the same.

## Contributing

Reports and pull requests are welcome in [Issues](https://github.com/saadfikri/rattle-mac/issues). The tests run with `bats test/rattle-mac.bats`.

## Credits

- [punnerud](https://github.com/punnerud/rattle): the port to ARM64 and macOS, and the compiler that this installs
- [The Rattle Foundation](https://github.com/rattle-foundation/rattle): Rattle as it is developed today
- [Anthropic](https://github.com/anthropics/rattle): the original Rattle

Apache 2.0. An independent community project, not affiliated with or endorsed by Anthropic.
