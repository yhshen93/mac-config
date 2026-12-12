#!/bin/bash
# Exercise setup with an isolated Homebrew prefix and no real installs or shell changes.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
test_root="$(mktemp -d "${TMPDIR:-/tmp}/mac-config-setup.XXXXXX")"
trap 'rm -rf -- "$test_root"' EXIT
home="$test_root/test home"
locks="$home/var/homebrew/locks"
mkdir -p "$home/bin" "$locks" "$home/.tmux/plugins/tpm/bin" "$test_root/scripts"
cp "$REPO_ROOT/setup.sh" "$REPO_ROOT/Brewfile" "$test_root/"
cp "$REPO_ROOT/scripts/setup.sh" "$test_root/scripts/"
touch "$test_root/scripts/"{sync,runtimes,nvim,doctor}.sh
ln -s /bin/zsh "$home/bin/zsh"
for command_path in "$home/bin/"{xcode-select,dscl,ya} "$home/.tmux/plugins/tpm/bin/install_plugins"; do
  ln -s /usr/bin/true "$command_path"
done
for command_name in sudo chsh git curl; do
  ln -s /usr/bin/false "$home/bin/$command_name"
done

cat > "$home/bin/brew" <<'EOF'
#!/bin/bash
set -eu
case "$*" in
  shellenv) exit 0 ;;
  --prefix) echo "$HOME"; exit 0 ;;
esac
echo "$*" >> "$HOME/calls"
case "$*" in
  'bundle check --no-upgrade '*)
    [[ "${HOMEBREW_NO_AUTO_UPDATE:-}" == 1 && -e "$HOME/installed" ]] ;;
  'bundle list --tap '*)
    [[ "${HOMEBREW_NO_AUTO_UPDATE:-}" == 1 ]]
    echo example/tap ;;
  'tap example/tap'|'help trust'|'trust --tap example/tap') ;;
  'bundle install --no-upgrade '*) touch "$HOME/installed" ;;
  *) exit 99 ;;
esac
EOF
cat > "$home/bin/sheldon" <<'EOF'
#!/bin/sh
echo "$*" >> "$HOME/sheldon-calls"
[ "$*" = lock ] && [ ! -f "$HOME/missing-plugin" ]
EOF
chmod +x "$home/bin/brew" "$home/bin/sheldon"

run_setup() {
  : > "$home/calls"
  : > "$home/sheldon-calls"
  env -i HOME="$home" SHELL="$home/bin/zsh" PATH="$home/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
    "$test_root/setup.sh" > "$test_root/log" 2>&1
}

# An already provisioned Mac must not need a writable Homebrew installation.
chmod 555 "$locks"
touch "$home/installed"
run_setup || { cat "$test_root/log"; exit 1; }
[[ "$(cat "$home/calls")" == 'bundle check --no-upgrade '* && "$(grep -c . "$home/calls")" == 1 ]]
[[ "$(cat "$home/sheldon-calls")" == $'lock --update\nlock' ]]

rm "$home/installed"
if [[ ! -w "$locks" ]]; then
  if run_setup; then echo 'FAIL: accepted missing dependencies' >&2; exit 1; fi
  grep -Fq "Homebrew 锁目录不可写: $locks" "$test_root/log"
fi
chmod 755 "$locks"
run_setup || { cat "$test_root/log"; exit 1; }
grep -Fxq 'trust --tap example/tap' "$home/calls"
[[ -f "$home/installed" && "$(grep -c '^bundle check ' "$home/calls")" == 2 ]]

touch "$home/missing-plugin"
if run_setup; then echo 'FAIL: ignored a failed Sheldon install' >&2; exit 1; fi
[[ "$(cat "$home/sheldon-calls")" == $'lock --update\nlock' ]]
echo 'All setup checks passed (offline).'
