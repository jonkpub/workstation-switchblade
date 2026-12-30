# ARM64 Linux and Omarchy

Build inside the target ARM64 Linux installation. The native launcher needs
a compatible graphical session, Vulkan driver and fonts. The CLI can run
without a launcher. Apple Silicon macOS and ARM64 Linux use different binaries.

## Build Switchblade on ARM64 Linux

Start in your `workstation-switchblade` checkout. Each fresh build resolves
the [latest stable Switchblade release](https://github.com/anomalyco/switchblade/releases/latest),
checks out its tag, uses the SDK's Blood toolchain and verifies the matching
ARM64 wgpu-native archive against GitHub's digest. Changed release metadata
or missing checksums stop the build. Run the build as your regular user.

```bash
cd ~/Projects/personal/workstation-switchblade
sudo pacman -S --needed git curl perl zsh python clang lld pkgconf unzip wayland wayland-protocols libxkbcommon libxcb freetype2 harfbuzz fontconfig cairo libpng vulkan-icd-loader noto-fonts
bin/build-switchblade --linux-arm64
```

Use the Vulkan driver for the installed GPU. The live guest used software
Vulkan (`vulkan-swrast`). To run the SDK's Linux release tests as part of the
build, use this command **instead** of the last line above:

```bash
SWITCHBLADE_RUN_TESTS=batch bin/build-switchblade --linux-arm64
```

Batch mode runs up to four SDK test files at a time with one compiler
worker, followed by the native host tests. Each batch uses a fresh compiler
store and object cache under `TMPDIR`, then removes both. This takes longer
but limits memory use on a live ISO. Choose a writable scratch directory
outside the checkout. A persistent build volume helps if space is tight.

The build adjusts the SDK target and updater fixtures for `linux-arm64`,
removes display variables for clipboard tests and selects Noto Sans for
font metrics. It leaves the upstream signature-checking tests enabled.

The outputs are `.build/switchblade-linux-arm64`, an unpaired extension
template and `.build/switchblade-sdk`. First install the `workspace` CLI separately for live pairing. Verify the executable and install it
only if the active path is free. Save the old binary privately before any
upgrade. This example uses an exclusive hard link on one filesystem.

```bash
(
  set -eu
  export PATH="$HOME/.local/bin:$PATH"
  mkdir -p "$HOME/.local/bin"
  .build/switchblade-linux-arm64 --version
  ln -T .build/switchblade-linux-arm64 "$HOME/.local/bin/switchblade"
  workspace switchblade --import "$PWD/.build"
  workspace switchblade --preview
  workspace switchblade --apply
  workspace switchblade --start
  workspace switchblade --show
)
```

Use `workspace switchblade --show` in a reviewed Hyprland binding. Direct
launch or the upstream login item can start an independent Home scan. The
[managed launcher](https://github.com/jonkpub/workstation/blob/main/docs/dev-stack.md#managed-launcher) starts hidden with an
empty native file index. Complete onboarding and look for **Dotfiles Power**.
Run `workspace dashboard` from another terminal. To remove only the
manual hard link, quit the launcher, check that `~/.local/bin/switchblade`
and `.build/switchblade-linux-arm64` are the same inode with
`test "$HOME/.local/bin/switchblade" -ef .build/switchblade-linux-arm64`,
and unlink only the active name. If either changed,
inspect both before proceeding.


## Reuse a verified build

The previously verified local package was `switchblade-0.1.21-linux-arm64.tar.gz`
(SHA-256 `ff75b06c9d2d37147b6695cc30860d5dead1c78989c92ff53f936fd65841c5c2`).
It used [Switchblade v0.1.21](https://github.com/anomalyco/switchblade/commit/c7be6a6791114dece2ce4ab4ad1a53af9ce95ba2),
Blood 0.0.28, Clang 19.1.7 and wgpu-native v29.0.1.1 in an Omarchy 4.6.3
ARM64 guest. It is an unsigned local-channel build with launcher, notices,
installer and README. It requires glibc 2.43+ and the libraries in its README.
Its ELF load segments have 64 KiB alignment. Check `getconf GNU_LIBC_VERSION`
and `getconf PAGESIZE` and retest on your actual hardware.

The original archive remains an unpublished draft in the source repository.
Only maintainers with draft access can retrieve it. For everyone else, or
once upstream stable advances, use the build above. In an empty directory:


```bash
(
  set -eu
  tag=$(gh api repos/anomalyco/switchblade/releases/latest --jq .tag_name)
  [[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
  name="switchblade-${tag#v}-linux-arm64.tar.gz"
  release="switchblade-$tag-linux-arm64"
  gh release download "$release" --repo jonkpub/dotfiles -p "$name" -p "$name.sha256"
  digest=$(gh release view "$release" --repo jonkpub/dotfiles --json assets \
    --jq ".assets[] | select(.name == \"$name\") | .digest")
  test "sha256:$(sha256sum "$name" | cut -d' ' -f1)" = "$digest"
  test "$tag" = v0.1.21
  echo "ff75b06c9d2d37147b6695cc30860d5dead1c78989c92ff53f936fd65841c5c2  $name" | sha256sum -c -
  tar -xzf "$name"
  bash install.sh --check
)
```

Read `README.md` and `install.sh` in the extracted directory. After review:

```bash
(
  set -eu
  export PATH="$HOME/.local/bin:$PATH"
  bash install.sh --apply
  cd ~/Projects/personal/workstation-switchblade
  bin/build-switchblade
  workspace switchblade --import "$PWD/.build"
  workspace switchblade --preview
  workspace switchblade --apply
  workspace switchblade --start
  workspace switchblade --show
)
```

The launcher and extension SDK must match. If a new stable tag appeared
between steps, use a fresh matching build. To undo an **archive install**,
quit the launcher and run `bash install.sh --rollback` from the unpacked
directory. This removes only the verified active link and keeps the versioned
executable for reactivation with `--apply`. The installer refuses replacements,
changed bytes, unsafe permissions and unexpected hard links. It does not
change shortcuts, settings, the extension or the Blood service.


## Hardware checks

The live image needed Zsh, Clang and LLD. The verified guest set `CC` and
`BLOOD_CC` to the same Clang 19.1.7 executable. If another compiler is needed,
export both variables before building. The guest used 4 KiB pages, software
Vulkan and a virtual display. Repeat rendering, shortcuts, suspend, external
display and power checks on the actual installation. Keep existing system
search, file and sleep tools enabled during evaluation.
