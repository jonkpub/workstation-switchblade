#!/bin/zsh -f
emulate -LR zsh
setopt errexit nounset pipefail
umask 077
cd "${0:A:h:h}"
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
export HOME=${scratch:A} PATH="${scratch:A}:$PATH"
printf '#!/bin/sh\necho "Linux x86_64"\n' > "$HOME/uname"
printf '#!/bin/sh\ntouch "$HOME/network"\nexit 2\n' > "$HOME/curl"
cp "$HOME/curl" "$HOME/gh"
chmod +x "$HOME"/{uname,curl,gh}
bin/install-launcher | grep -q 'Preview only'
[[ ! -e $HOME/.local ]]
ln -s "$HOME" "$HOME/.local"
if bin/install-launcher --apply; then exit 1; fi
rm "$HOME/.local"
mkdir -p "$HOME/.local/bin"
print keep > "$HOME/.local/bin/switchblade"
if bin/install-launcher --apply; then exit 1; fi
[[ $(<"$HOME/.local/bin/switchblade") == keep && ! -e $HOME/network ]]
print 'Launcher preview and destination checks passed'
# Exercise the complete installer against a synthetic versioned Linux release.
case $OSTYPE in
  linux*) ;;
  *) print 'Versioned Linux install runs on Linux.'; exit 0 ;;
esac
fixture="$HOME/repo"
mkdir -p "$fixture"/{bin,.build}
cp bin/{install-launcher,switchblade-release.zsh} "$fixture/bin/"
print "v9.8.7 ${(l:40::a:)${:-a}} ${(l:64::b:)${:-b}}" >"$fixture/.build/switchblade-sdk"
cat >"$HOME/curl" <<'SH'
#!/bin/sh
set -eu
case "$*" in
  *https://api.github.com/repos/anomalyco/switchblade/releases/latest)
    echo '{"tag_name":"v9.8.7","assets":[{"name":"switchblade-9.8.7-linux-x64","digest":"sha256:ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"}]}' ;;
  *https://github.com/anomalyco/switchblade/releases/download/v9.8.7/switchblade-9.8.7-linux-x64\ -o\ *)
    for output do :; done
    printf abc > "$output" ;;
  *) exit 3 ;;
esac
SH
cat > "$HOME/git" <<'SH'
#!/bin/sh
set -eu
test "$1" = ls-remote
test "$4" = refs/tags/v9.8.7
printf '%040d\t%s\n' 1 "$4"
printf '%s\t%s\n' aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa "$5"
SH
chmod 700 "$HOME/git"
rm "$HOME/.local/bin/switchblade"
if "$fixture/bin/install-launcher" --apply 2>/dev/null; then exit 1; fi
[[ ! -e "$HOME/.local/bin/switchblade" ]]
print -rn abc > "$fixture/.build/switchblade-template.wasm"
print "v9.8.7 ${(l:40::c:)${:-c}} ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" >"$fixture/.build/switchblade-sdk"
if "$fixture/bin/install-launcher" --apply; then exit 1; fi
[[ ! -e "$HOME/.local/bin/switchblade" ]]
print "v9.8.7 ${(l:40::a:)${:-a}} ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" > "$fixture/.build/switchblade-sdk"
"$fixture/bin/install-launcher" --apply
[[ -x $HOME/.local/bin/switchblade && $(<"$HOME/.local/bin/switchblade") == abc ]]
print 'Versioned Linux launcher installation passed'
