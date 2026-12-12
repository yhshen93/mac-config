#!/bin/bash
# Exercise configuration and checks offline, without starting Yazi or installing packages.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
test_root="$(mktemp -d "${TMPDIR:-/tmp}/mac-config-yazi-test.XXXXXX")"
trap 'rm -rf -- "$test_root"' EXIT
export HOME="$test_root/test home" PATH="$test_root/bin:/usr/bin:/bin:/usr/sbin:/sbin"
unset YAZI_CONFIG_HOME XDG_CONFIG_HOME ZDOTDIR
mkdir -p "$HOME" "$test_root/bin"
for command_name in yazi ya; do
  cat > "$test_root/bin/$command_name" <<'EOF'
#!/bin/sh
touch "$HOME/unexpected-invocation"
exit 99
EOF
  chmod +x "$test_root/bin/$command_name"
done

config_dir="$HOME/.config/yazi"
"$REPO_ROOT/scripts/setup.sh" --dry-run > "$test_root/plan"
grep -Fq 'ya pkg install' "$test_root/plan"
grep -Fq "$config_dir/package.toml" "$test_root/plan"
[[ ! -e "$config_dir" ]]

# Migrate an old directory link without writing through it or losing unmanaged files.
mkdir -p "$HOME/.config" "$test_root/old"
echo 'original' > "$test_root/old/init.lua"
echo 'custom' > "$test_root/old/keymap.toml"
ln -s "$test_root/old" "$config_dir"
"$REPO_ROOT/scripts/sync.sh" --dry-run yazi
[[ -L "$config_dir" ]]
"$REPO_ROOT/scripts/sync.sh" yazi
[[ ! -L "$config_dir" && "$(cat "$config_dir/keymap.toml")" == custom ]]
[[ "$(cat "$test_root/old/init.lua")" == original && ! -e "$test_root/old/yazi.toml" ]]
for file in init.lua yazi.toml package.toml; do
  [[ -L "$config_dir/$file" && "$config_dir/$file" -ef "$REPO_ROOT/configs/yazi/$file" ]]
done

if "$REPO_ROOT/scripts/doctor.sh" yazi > "$test_root/check" 2>&1; then
  echo 'FAIL: doctor accepted a missing Git plugin' >&2
  exit 1
fi
grep -Fq 'ya pkg install' "$test_root/check"
mkdir -p "$config_dir/plugins/git.yazi"
echo '-- fixture' > "$config_dir/plugins/git.yazi/main.lua"
"$REPO_ROOT/scripts/sync.sh" yazi
"$REPO_ROOT/scripts/doctor.sh" yazi
if PATH=/usr/bin:/bin:/usr/sbin:/sbin "$REPO_ROOT/scripts/doctor.sh" yazi > "$test_root/check" 2>&1; then
  echo 'FAIL: doctor accepted missing Yazi commands' >&2
  exit 1
fi
grep -Fq '缺少 yazi；' "$test_root/check"
grep -Fq '缺少 ya；' "$test_root/check"
"$REPO_ROOT/scripts/collect.sh" --dry-run yazi > "$test_root/collect"
[[ "$(grep -c '内容相同' "$test_root/collect")" == 3 ]]

export XDG_CONFIG_HOME="$HOME/xdg"
"$REPO_ROOT/scripts/sync.sh" yazi
[[ -L "$XDG_CONFIG_HOME/yazi/init.lua" ]]
export YAZI_CONFIG_HOME="$HOME/custom yazi"
"$REPO_ROOT/scripts/sync.sh" yazi
[[ -L "$YAZI_CONFIG_HOME/init.lua" && ! -e "$HOME/unexpected-invocation" ]]
echo 'All Yazi setup checks passed (offline).'
