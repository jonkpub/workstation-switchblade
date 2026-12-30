# Workstation for Switchblade

A Blood extension with Apps, Review and System as the default dashboard. Browse scoped files and previews, check health and power, review updates, manage to-dos and reach local AI tools. Existing widget order and disabled cards are preserved. The extension keeps the `dotfiles` command ID so launcher layouts survive upgrades.

Build and test the unpaired extension from this checkout alone. Live panels require the authenticated [workstation service](https://github.com/jonkpub/workstation). No shell profile or personal dotfiles are required.

## Build

On Apple Silicon macOS or glibc Linux, install Git, Zsh, Bash, curl, Perl (`JSON::PP` and `Digest::SHA`), Clang, LLVM LLD (`wasm-ld` on PATH), tar and Python 3. An authenticated GitHub CLI is optional for release discovery.

```sh
git clone https://github.com/jonkpub/workstation-switchblade.git
cd workstation-switchblade
bin/build-switchblade
python3 -I tests/template.py
cat .build/switchblade-sdk
```

Every fresh build discovers the [latest stable release](https://github.com/anomalyco/switchblade/releases/latest), checks the tag against upstream Git, and uses that SDK's verified Blood toolchain. The build runs the extension checks and tests before emitting:

- `.build/switchblade-template.wasm` — unpaired module, with one reserved key slot.
- `.build/switchblade.toml` — commands, widgets and permissions.
- `.build/switchblade-sdk` — release tag, upstream commit and module SHA-256.

The historical verification target was Switchblade **v0.1.21** with Blood **0.0.28** and extension **0.9.0**. Future builds discover their own versions. A missing digest, incompatible SDK or changed manifest requires review. The receipt is an integrity check; import only builds you trust.

## Launcher and pairing

For a new Apple Silicon or Linux x86-64 installation, `bin/install-launcher` previews the user-local target. `bin/install-launcher --apply` downloads the matching release, verifies its digest and checks the macOS signature where applicable. It refuses occupied destinations. On [ARM64 Linux](docs/arm64.md) build the launcher locally or use a verified matching archive.

Install `workspace` from the workstation repository, ensure `~/.local/bin` is on PATH, and run from this checkout:

```sh
workspace switchblade --import "$PWD/.build"
workspace switchblade --preview
# Save work and quit the launcher before applying.
workspace switchblade --apply
workspace service --status
workspace switchblade --start
workspace switchblade --show
```

`--apply` pairs a private copy and enables the per-user service on `127.0.0.1:47651`. Use the managed launcher entry points to keep the native Home index empty. A direct launcher start or an upstream login item can scan Home. Keep the service key, paired `plugin.wasm`, receipts and settings private.

Before upgrading, save the previous host and installation privately. Reimporting the same template is a no-op. `--import "$PWD/.build" --replace` retains the previous template and prints its path. To restore it, import that path with `--replace`, restore the matching host, preview and pair again. See the [activation and recovery guide](https://github.com/jonkpub/workstation/blob/main/docs/dev-stack.md#managed-launcher) before changing a running service. Quit the launcher before removing a host. Remove only the app or executable you installed, after confirming it still matches the verified build.

## Verify

```sh
zsh tests/switchblade-release-test.zsh
zsh tests/launcher-test.zsh
bin/build-switchblade
python3 -I tests/template.py
```

[MIT license](LICENSE) · [Third-party notices](NOTICE.md)
