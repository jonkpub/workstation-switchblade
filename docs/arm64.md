# ARM64 Linux and Omarchy

Build inside the target ARM64 Linux installation. The native launcher needs
a compatible graphical session, Vulkan driver and fonts. The CLI can run
without a launcher. Apple Silicon macOS and ARM64 Linux use different binaries.

## Build Switchblade on ARM64 Linux

Start in your `workstation-switchblade` checkout. Each build resolves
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
Vulkan (`vulkan-swrast`).

For a full SDK regression on a live image, choose a small batch:

```bash
SWITCHBLADE_RUN_TESTS=batch SWITCHBLADE_TEST_BATCH_SIZE=2 bin/build-switchblade --linux-arm64
```

Batch mode asks Blood for the SDK test list and checks each result against
it. Files containing only fixtures stay in the SDK and do not become empty
test runs. Choose 1–4 files with tests per batch (default 4). Each group
uses one compiler worker, a private store and a fresh object cache in
`TMPDIR`. If the OS kills a worker, the unfinished group is split in half
when possible. Native host tests follow. On a small guest choose a writable
scratch volume outside the checkout and start with one or two files per
batch. The SDK regression requests a fresh build; ordinary edits can use
the cached launcher.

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

For a panel change on a machine with a matching launcher, [import a
portable export](../README.md#copy-the-extension-to-another-machine).
Use `bin/build-switchblade --linux-arm64` if you also need a native launcher.
An unchanged launcher is verified and reused independently of panel edits.

Reference build: `switchblade-0.1.22-linux-arm64.tar.gz` (SHA-256
`9fc462ef138b0c85479de571eb405c25b5b8fbd0cf48c99e93eeb149cb808787`).
This is an unsigned local archive of [Switchblade v0.1.22](https://github.com/anomalyco/switchblade/commit/05a12580bd83a700ac58c52e257238fc7b6af131),
built on Omarchy 4.6.3 ARM64 with Blood 0.0.28, Clang 19.1.7 and
wgpu-native v29.0.1.1. It requires glibc 2.43+ and the runtime libraries
listed in its README. The ELF load segments have 64 KiB alignment; verify
the actual device and graphics driver before relying on it.

There is no public download for this reference archive. If you have a
trusted copy, check the current release and archive in an empty directory.
Use the fresh build above if the version changed or a check fails.

```bash
(
  set -eu
  tag=$(gh api repos/anomalyco/switchblade/releases/latest --jq .tag_name)
  name="switchblade-${tag#v}-linux-arm64.tar.gz"
  test "$name" = switchblade-0.1.22-linux-arm64.tar.gz
  echo "9fc462ef138b0c85479de571eb405c25b5b8fbd0cf48c99e93eeb149cb808787  $name" | sha256sum -c -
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
