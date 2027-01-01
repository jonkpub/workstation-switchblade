#!/bin/zsh -f
# Local SDK fixture. Never run a guest binary or contact a remote.
emulate -LR zsh
setopt errexit nounset pipefail
umask 077
cd "${0:A:h:h}"
scratch=$(mktemp -d "${TMPDIR:-/tmp}/extension-test.XXXXXXXX")
scratch=${scratch:A}
trap 'chmod -R u+w "$scratch"; rm -rf -- "$scratch"' EXIT
mkdir -p "$scratch"/{tools,repo,source/{scripts,libs/plugin,src/updater,.github/workflows}}
cp -R bin plugin lib tests LICENSE NOTICE.md "$scratch/repo/"
export HOME=$scratch PATH="$scratch/tools:$PATH" GIT_ALLOW_PROTOCOL=file GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0=url.file://$scratch/source.insteadOf
export GIT_CONFIG_VALUE_0=https://github.com/anomalyco/switchblade.git
unset CI GITHUB_ACTIONS SWITCHBLADE_SDK SWITCHBLADE_RUN_TESTS GH_TOKEN GITHUB_TOKEN
cd "$scratch"
cat >tools/uname <<'SH'
#!/bin/sh
echo 'Linux aarch64'
SH
for f in gh wasm-ld; do print '#!/bin/sh\nexit 1' > "tools/$f"; done
cat >tools/curl <<'SH'
#!/bin/sh
case "$*" in
  *switchblade/releases/latest) cat "$HOME/latest" ;;
  *wgpu-native/releases/tags/*) cat "$HOME/gpu" ;;
  *wgpu-linux-aarch64-release.zip*) for f do :; done; cp "$HOME/wgpu.zip" "$f" ;;
  *) exit 2 ;;
esac
SH
chmod +x tools/*
python3 -I - <<'PY'
import hashlib, json, zipfile
from pathlib import Path
with zipfile.ZipFile("wgpu.zip", "w") as z:
    z.writestr("fixture", "empty")
sha = hashlib.sha256(Path("wgpu.zip").read_bytes()).hexdigest()
Path("gpu").write_text(json.dumps({"tag_name": "v1.2.3", "assets": [
    {"name": "wgpu-linux-aarch64-release.zip", "digest": "sha256:" + sha}]}))
PY
cd source
print fixture > libs/plugin/fixture
print 'Fixture compiler license' >scripts/LICENSE
print 'Unicode license fixture' >scripts/UNICODE-LICENSE.txt
print 'Fixture SDK license' >LICENSE
print 'gfx-rs/wgpu-native/releases/download/v1.2.3/wgpu-linux-x86_64-release.zip' >.github/workflows/release.yml
print 'SWITCHBLADE_LINUX_TARGET="linux-x64"' >scripts/write-build-info.sh
print 'linux-x64' >src/updater/updater_tests.blood
cat >scripts/toolchain.sh <<'SH'
BLOOD=${SWITCHBLADE_BLOOD:-"$ROOT/scripts/compiler"}
BLOOD_TAG=1.2.3
BLOOD_MACOS_TAR_SHA256=$(printf '%064d' 0)
BLOOD_MACOS_SHA256=$(shasum -a 256 < "$ROOT/scripts/compiler" | cut -d' ' -f1)
ensure_std_store() { export BLOOD_STD_STORE="${BLOOD%/*}/std-store"; }
SH
print '#!/bin/sh\ntouch "$HOME/installer-called"\nexit 1' >scripts/install-toolchain.sh
cat >scripts/compiler <<'SH'
#!/bin/sh
if test -n "${SWITCHBLADE_BLOOD:-}"; then
  test "$2" = "$BLOOD_DB" || exit 1
  if test "$3" = test; then echo report > "$BLOOD_DB/test-report"; fi
fi
test ! -e "$HOME/fail"
SH
chmod +x scripts/compiler
cat >scripts/build-linux.sh <<'SH'
set -eu
cd "$(dirname "$0")/.."
cp scripts/write-build-info.sh src/build_info.blood
mkdir .build
printf '#!/bin/sh\necho "switchblade %s (local)"\n' "$SWITCHBLADE_VERSION" > .build/switchblade
chmod 755 .build/switchblade
echo native >> "$HOME/calls"
SH
cat >scripts/build-plugin.sh <<'SH'
set -eu
echo plugin >> "$HOME/calls"
test ! -e "$HOME/fail"
printf '\0asm\1\0\0\0' > "$1/plugin.wasm"
if test -e "$HOME/bad-module"; then printf "DOTFILES_LOCAL_KEY_V1" >> "$1/plugin.wasm"; fi
SH
git init --template= -q
publish() {
  print '{"tag_name":"v'$1'"}' > "$HOME/latest"
  print "$1" > version
  git add -A
  git -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm "$1"
  git tag "v$1"
}
publish 9.8.7
cd ../repo
if bin/build-switchblade --leased || bin/build-switchblade --leased --linux-arm64; then exit 1; fi
if [[ $OSTYPE == darwin* && $CPUTYPE == arm64 ]]; then
  (
    # A separate output directory keeps the ordinary reuse tests cold.
    mkdir -p "$scratch"/{leased,shared/std-store}
    cp -R bin plugin lib tests LICENSE NOTICE.md "$scratch/leased/"
    cd "$scratch/leased"
    export WORKSPACE_LEASE=lease-00000000000000000000000000000000
    export TMPDIR="$scratch/scratch/$WORKSPACE_LEASE/work/tmp"
    export BLOOD_DB="${TMPDIR:h}/db"
    export BLOOD_VERIFIED_COMPILER="$scratch/shared/blood" BLOOD_VERIFIED_VERSION=1.2.3
    export BLOOD_VERIFIED_ARCHIVE_SHA256=$(printf '%064d' 0)
    mkdir -p "$TMPDIR" "$BLOOD_DB"
    cp "$scratch/source/scripts/compiler" "$BLOOD_VERIFIED_COMPILER"
    : > "$HOME/calls"
    bin/build-switchblade --leased
    bin/build-switchblade --leased
    [[ $(<"$HOME/calls") == plugin && ! -e $HOME/installer-called ]]
    [[ $(<"$BLOOD_DB/test-report") == report ]]
    if BLOOD_DB=$HOME bin/build-switchblade --leased; then exit 1; fi
    cp .build/switchblade-sdk "$scratch/last-good"
    if BLOOD_VERIFIED_VERSION=9.9.9 bin/build-switchblade --leased; then exit 1; fi
    if BLOOD_VERIFIED_ARCHIVE_SHA256=$(printf '%064d' 1) bin/build-switchblade --leased; then exit 1; fi
    chmod 755 "$TMPDIR"
    if bin/build-switchblade --leased; then exit 1; fi
    chmod 700 "$TMPDIR"
    chmod 755 "$BLOOD_DB"
    if bin/build-switchblade --leased; then exit 1; fi
    chmod 700 "$BLOOD_DB"
    print '# drift' >> "$BLOOD_VERIFIED_COMPILER"
    if bin/build-switchblade --leased --force; then exit 1; fi
    cmp .build/switchblade-sdk "$scratch/last-good"
    [[ $(<"$HOME/calls") == plugin && ! -e $HOME/installer-called ]]
    [[ -z "$(ls -A "$TMPDIR")" ]]
  )
fi
check() {
  local want=$1
  shift
  : > "$HOME/calls"
  bin/build-switchblade --linux-arm64 "$@"
  [[ $(paste -sd, "$HOME/calls") == $want ]] || { print -u2 "Expected: $want"; exit 1; }
  python3 -I tests/template.py >/dev/null
}
if SWITCHBLADE_RUN_TESTS=batch SWITCHBLADE_TEST_BATCH_SIZE=0 bin/build-switchblade --linux-arm64; then exit 1; fi
check native,plugin
check ''
print '\n# Manifest only' >> plugin/switchblade.toml
check ''
print '// changed panel' >>plugin/panels.blood
check plugin
print invalid >.build/switchblade-template.wasm
check plugin
print invalid >.build/switchblade-linux-arm64
check native
touch "$HOME/fail"
print '// changed test' >>plugin/panels_tests.blood
if bin/build-switchblade --linux-arm64; then exit 1; fi
rm "$HOME/fail"
check ''
print 'private data' > .build/do-not-export
bin/build-switchblade --export "$HOME/portable"
(cd "$HOME/portable"; [[ $(ls -A | wc -l) -eq 4 ]]
  [[ ! -e do-not-export && ! -e switchblade-linux-arm64 && ! -e sdk.pack ]]
  if command -v sha256sum >/dev/null; then sha256sum -c SHA256SUMS; else shasum -a 256 -c SHA256SUMS; fi)
python3 -I lib/template.py --verify-export "$HOME/portable"
cp "$HOME/portable/SHA256SUMS" "$HOME/checks"
print invalid > "$HOME/portable/SHA256SUMS"
if python3 -I lib/template.py --verify-export "$HOME/portable"; then exit 1; fi
mv "$HOME/checks" "$HOME/portable/SHA256SUMS"
ln -s "$HOME/portable" "$HOME/alias"
if python3 -I lib/template.py --verify-export "$HOME/alias"; then exit 1; fi
# A bad staged module must not replace a good one or its receipt.
touch "$HOME/bad-module"
if bin/build-switchblade --force; then exit 1; fi
rm "$HOME/bad-module"
for name in switchblade-template.wasm switchblade-sdk switchblade.toml; do
  cmp "$HOME/portable/$name" ".build/$name"
done
check ''
print '# linker replaced' >> "$HOME/tools/wasm-ld"
check plugin
check ''
if bin/build-switchblade --export "$HOME/portable"; then exit 1; fi
print 'corrupt' > .build/switchblade-template.wasm
if python3 -I lib/template.py --export "$HOME/bad"; then exit 1; fi
[[ ! -e $HOME/bad ]]
check plugin
(cd ../source; publish 9.8.8)
check native,plugin
check native,plugin --force
CI=true check native,plugin
GITHUB_ACTIONS=true check native,plugin --export "$HOME/ci-export"
[[ $(ls -A "$HOME/ci-export/licenses" | wc -l) -eq 5 ]]
python3 -I lib/template.py --verify-export "$HOME/ci-export"
SWITCHBLADE_SDK="$HOME/source" check native,plugin
check ''
print invalid >.build/sdk.pack
print '// edit after corrupted pack' >>plugin/apps.blood
if bin/build-switchblade; then exit 1; fi
check native,plugin --force
chmod 666 .build/switchblade-sdk
if bin/build-switchblade; then exit 1; fi
chmod 600 .build/switchblade-sdk
print keep > "$HOME/outside"
mv .build/switchblade.toml .build/original
ln -s "$HOME/outside" .build/switchblade.toml
if bin/build-switchblade; then exit 1; fi
[[ $(<"$HOME/outside") == keep ]]
print 'Incremental plugin and launcher checks passed'
