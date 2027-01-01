# Reuse only local, unpaired outputs. Resolve the current release independently
# on every invocation. A local receipt is not a signature for distribution.
switchblade_key() {
  perl -MDigest::SHA -e '
    my $s = Digest::SHA->new(256);
    $s->add(shift, "\0");
    for my $k (qw(BLOOD_CC CC BLOOD_CPU CPATH LIBRARY_PATH SDKROOT DEVELOPER_DIR MACOSX_DEPLOYMENT_TARGET)) {
      $s->add($k, "\0", $ENV{$k} // "", "\0");
    }
    for my $f (@ARGV) {
      die "Expected a regular build input: $f\n" unless -f $f && !-l $f;
      open my $in, "<", $f or die "$f: $!";
      $s->add($f, "\0", -s $in, "\0")->addfile($in);
      close $in or die "$f: $!";
    }
    print $s->hexdigest;
  ' "$@"
}

# Include compiler changes even when a tool was replaced at the same path.
# Do not retain paths or environment values in the local receipt.
switchblade_tools() {
  local name exe
  for name in "$@"; do
    exe=$(whence -p -- "$name") || exe=
    perl -e 'my $p = shift; print join(":", $p, (stat $p)[0,1,7,9,10]), "\n";' "$exe"
  done
}

switchblade_current() {
  local binary=$1 key=$2 receipt=$3 hash
  [[ -f $binary && -f $receipt && -O $binary && -O $receipt ]] || return 1
  hash=$(switchblade_sha256 "$binary") || return 1
  [[ $(<"$receipt") == "$key $hash" ]]
}

# A Git pack caches data, never a working tree, Git config or compiler. Import
# into a fresh repository and verify the full object graph against the remote
# commit before running any upstream code.
switchblade_sdk() {
  local pack=.build/sdk.pack source=${SWITCHBLADE_SDK:-$url}
  if [[ $fresh == no && -z ${SWITCHBLADE_SDK:-} && -f $pack && -f $pack.commit &&
        $(<"$pack.commit") == "$revision" ]]; then
    print "Reusing SDK objects for $tag"
    git init -q --template= "$sdk" || return 1
    print -r -- "$revision" > "$sdk/.git/shallow" || return 1
    git -C "$sdk" index-pack --strict --stdin < "$pack" >/dev/null || return 1
    git -C "$sdk" fsck --strict --no-progress "$revision" >/dev/null || return 1
    git -C "$sdk" checkout -q --detach "$revision" || return 1
  else
    git clone -q --no-local --template= --depth 1 --branch "$tag" -- "$source" "$sdk" || return 1
    [[ $(git -C "$sdk" rev-parse HEAD) == "$revision" ]] || return 1
    if [[ -z ${SWITCHBLADE_SDK:-} ]]; then
      git -C "$sdk" pack-objects --revs --stdout <<< "$revision" > "$stage/objects" || return 1
      print -r -- "$revision" > "$stage/commit" || return 1
      mv -f "$stage/objects" "$pack" || return 1
      mv -f "$stage/commit" "$pack.commit" || return 1
    fi
  fi
  [[ $(git -C "$sdk" rev-parse HEAD) == "$revision" ]]
}

# Use the SDK's own pin independently of the provider. The provider holds
# the tree lease and validates the complete std-store before and after use.
switchblade_verify_shared() {
  bash -euo pipefail -c '
    ROOT=$1
    source "$ROOT/scripts/toolchain.sh"
    [[ $BLOOD == "$BLOOD_VERIFIED_COMPILER" &&
       $BLOOD_TAG == "$BLOOD_VERIFIED_VERSION" &&
       $BLOOD_MACOS_SHA256 =~ ^[0-9a-f]{64}$ &&
       $BLOOD_MACOS_TAR_SHA256 == "$BLOOD_VERIFIED_ARCHIVE_SHA256" ]] || exit 1
    ensure_std_store
    [[ $BLOOD_STD_STORE == "${BLOOD%/*}/std-store" ]] || exit 1
    [[ $(shasum -a 256 < "$BLOOD" | cut -d" " -f1) == "$BLOOD_MACOS_SHA256" ]]
  ' _ "$1"
}

# The official installer checks the archive against the selected SDK's pin
# on every extraction. Reuse the same unmodified tarball as the CLI builds.
switchblade_compiler() {
  local platform version archive cache parent
  if [[ $fresh == yes ]]; then
    bash "$sdk/scripts/install-toolchain.sh"
    return
  fi
  case "$(uname -sm)" in
    'Linux x86_64') platform=linux-x86_64 ;;
    'Linux aarch64'|'Linux arm64') platform=linux-arm64 ;;
    'Darwin arm64') platform=macos-arm64 ;;
    *) print -u2 'No supported SDK compiler for this host.'; return 1 ;;
  esac
  version=$(bash -eu -c 'ROOT=$1; source "$ROOT/scripts/toolchain.sh"; echo "$BLOOD_TAG"' _ "$sdk") || return 1
  [[ $version =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] || return 1
  archive="blood-$version-$platform.tar.gz"
  parent="${XDG_CACHE_HOME:-$HOME/.cache}/jonkpub/blood"
  [[ $parent == /* && ${parent:A} == "$parent" && ! -L $parent ]] || return 1
  mkdir -p -- "$parent" || return 1
  [[ -O $parent && -d $parent ]] || return 1
  zstat -H info "$parent" || return 1
  (( (info[mode] & 8#22) == 0 )) || return 1
  cache="$parent/$archive"
  [[ ! -L $cache ]] || return 1
  if [[ -e $cache ]]; then
    [[ -O $cache && -f $cache ]] || return 1
    bash "$sdk/scripts/install-toolchain.sh" --tarball "$cache"
  else
    curl -q -fsSL --retry 3 --proto '=https' --proto-redir '=https' \
      "https://github.com/anomalyco/blood/releases/download/v$version/$archive" -o "$stage/$archive" || return 1
    bash "$sdk/scripts/install-toolchain.sh" --tarball "$stage/$archive" || return 1
    (
      pending=$(mktemp "$parent/.archive.XXXXXXXX") || exit 1
      trap 'rm -f -- "$pending"' EXIT
      cat "$stage/$archive" > "$pending" || exit 1
      ln "$pending" "$cache" || [[ -f $cache && ! -L $cache ]]
    )
  fi
}
