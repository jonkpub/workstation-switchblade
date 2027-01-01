# Workstation for Switchblade

## Resident transport security hold

The guest sends no HTTP requests or bearer, accepts no HTTP response, and has no HTTP capability. Build the static unpaired template for offline verification only. Managed pairing, installation, launch and resident service are held pending independently audited mutual authentication. Do not pair old artifacts or run a legacy guest. Existing installed artifacts and credentials require separate reviewed retirement: quit/disable the legacy guest first, then stop the old resident service.


A Blood extension with Apps, Review and System as the default dashboard. Browse scoped files and previews, check health and power, review updates, manage to-dos and reach local AI tools. Existing widget order and disabled cards are preserved. The extension keeps the `dotfiles` command ID so launcher layouts survive upgrades.

Build and test the unpaired extension from this checkout alone. Live panels are held until the [workstation service](https://github.com/jonkpub/workstation) can mutually authenticate its peer. No shell profile or personal dotfiles are required.

## Build

On Apple Silicon macOS or glibc Linux, install Git, Zsh, Bash, curl, Perl (`JSON::PP` and `Digest::SHA`), Clang, LLVM LLD (`wasm-ld` on PATH), tar and Python 3.11+. An authenticated GitHub CLI is optional for release discovery.

```sh
git clone https://github.com/jonkpub/workstation-switchblade.git
cd workstation-switchblade
bin/build-switchblade
python3 -I tests/template.py
cat .build/switchblade-sdk
```

Every build discovers the [latest stable release](https://github.com/anomalyco/switchblade/releases/latest), checks the tag against upstream Git, and uses that SDK's verified Blood toolchain. A fresh build runs extension checks and tests before emitting:

- `.build/switchblade-template.wasm` — static unpaired module, no reserved key slot or HTTP endpoint.
- `.build/switchblade.toml` — commands, widgets and permissions.
- `.build/switchblade-sdk` — release tag, upstream commit and module SHA-256.

The verified reference used Switchblade **v0.1.22** with Blood **0.0.28** and extension **0.9.0**. Future builds discover their own versions. A missing digest, incompatible SDK or changed manifest requires review. The receipt is an integrity check; import only builds you trust.

## After an edit

Run `bin/build-switchblade` on one machine. It resolves the latest stable
release and Git commit every time, including on a cache hit. If release
discovery fails, the build stops. Unchanged inputs reuse the checked module
and tests. A manifest edit updates the manifest; a test edit runs the checks
again without relinking WebAssembly. Editing a panel rebuilds the module,
while the native launcher stays in place. A permissions change also needs
review in Workstation before the service will import that manifest.

When compilation is needed, Git verifies cached SDK objects against the
resolved commit in a clean checkout. The SDK checks a matching Blood
installation or verifies its release archive before extraction. The archive
cache is `${XDG_CACHE_HOME:-$HOME/.cache}/jonkpub/blood`. Use `--force`
after a failed cache check. Explicit SDK overrides, SDK test runs and CI
also request a fresh build. A local override must match the upstream tag.

## Leased plugin builds on Apple Silicon

Use compatible checkouts of Workstation and Blood Toolchain, a verified
local release archive, and its matching compiler and std-store. Resolve
their absolute paths before entering the isolated home. For example,
from the extension checkout:

```sh
"$workstation/bin/workspace" run --memory-mib 1536 --scratch-mib 1024 \
  --isolated-home -- "$provider/bin/with-blood" --verified \
  --version 0.0.28 --archive "$archives/blood-0.0.28-macos-arm64.tar.gz" \
  --toolchain "$HOME/.blood/toolchains/v0.0.28" -- bin/build-switchblade --leased
```

Workstation admits and supervises the foreground job. The provider checks
the full tree and holds the compiler lock. `--leased` consumes those
inputs; the environment alone cannot authenticate a lease. On a rebuild
the selected SDK must independently agree on compiler path, executable
hash, archive digest, version and std-store. A mismatch stops the build
without invoking the installer. Follow the SDK and provider pins if they
change. A leased build still resolves the current stable release online.

The temporary SDK checkout and guest checks use private job scratch on the
output volume. Blood test reports go through the job's database so the
supervisor can preserve them. The verified Git pack, local receipts and unpaired output
remain in `.build`. Leased cache keys include the compiler release and
archive digest. Interrupted jobs can leave an SDK checkout; keep unknown
files for inspection. The launcher is cooperative and supplies no OS quota.
To roll back, finish the job, reap with the matching Workstation kit and
return to the ordinary plugin command. No pairing or service changes.

## Copy the extension to another machine

```sh
bin/build-switchblade --export "$(pwd -P)/unpaired"
```

Choose a new absolute directory. Copy only that export, keeping the printed
`SHA256SUMS` digest separately. A successful, trusted [CI build](https://github.com/jonkpub/workstation-switchblade/actions/workflows/build.yml)
also provides `workstation-switchblade-unpaired` for 14 days, with license
notices. Confirm the source revision before using it. Never copy an entire
`.build` directory, service key or paired `plugin.wasm`.

On the receiving machine, use a private local path. From the matching
extension checkout, check the digest against the original and verify the
three files before importing:

```sh
bundle=/absolute/path/to/unpaired
if command -v sha256sum >/dev/null; then
  sha256sum "$bundle/SHA256SUMS"
else
  shasum -a 256 "$bundle/SHA256SUMS"
fi
python3 -I lib/template.py --verify-export "$bundle"
cat "$bundle/switchblade-sdk"
workspace switchblade --import "$bundle"
```

`bin/install-launcher --from "$bundle"` previews a matching new Mac or
Linux x86-64 installation. Add `--apply` to check the current stable tag,
commit and host download. On Linux ARM64 use the [native build or matching
archive](docs/arm64.md). If the SDK changed, export again before pairing.
Only the unpaired WebAssembly and its metadata travel across platforms.
Proceed from `workspace switchblade --preview` below.

## Launcher and pairing

For a new Apple Silicon or Linux x86-64 installation, `bin/install-launcher` previews the user-local target. `bin/install-launcher --apply` downloads the matching release, verifies its digest and checks the macOS signature where applicable. It refuses occupied destinations. On [ARM64 Linux](docs/arm64.md) build the launcher locally or use a verified matching archive.

The standalone upstream launcher installer remains independent. Do not use it to launch a previously paired Dotfiles guest. Import the new static template only into offline fixtures; managed pairing and launch refuse, and no service credential is generated by the guest build.

## Verify

```sh
zsh tests/switchblade-release-test.zsh
zsh tests/launcher-test.zsh
zsh tests/incremental-test.zsh
python3 -I tests/test_sdk_batches.py
bin/build-switchblade
python3 -I tests/template.py
```

[MIT license](LICENSE) · [Third-party notices](NOTICE.md)
