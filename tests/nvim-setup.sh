#!/bin/bash
# Exercise real Git checkouts entirely offline; the editor must never be started.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
test_root="$(mktemp -d "${TMPDIR:-/tmp}/mac-config-nvim-test.XXXXXX")"
trap 'rm -rf -- "$test_root"' EXIT
test_log="$test_root/last.log"

export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_ALLOW_PROTOCOL=file
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
mkdir -p "$test_root/bin" "$test_root/source"
cat > "$test_root/bin/nvim" <<'EOF'
#!/bin/sh
echo 'The setup/check must not start Neovim' >&2
exit 99
EOF
chmod +x "$test_root/bin/nvim"
export PATH="$test_root/bin:$PATH"
git init -q "$test_root/source"
printf '%s\n' '-- test fixture' > "$test_root/source/init.lua"
git -C "$test_root/source" add init.lua
git -C "$test_root/source" -c user.name=Test -c user.email=test@example.invalid commit -qm fixture

# Preserve the configured GitHub origin while cloning from the local fixture.
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="url.$test_root/source.insteadOf"
export GIT_CONFIG_VALUE_0=https://github.com/yhshen93/astronvim_config.git

expect_success() {
  local description="$1" config_dir="$2"
  shift 2
  if ! XDG_CONFIG_HOME="$config_dir" /bin/bash "$REPO_ROOT/scripts/nvim.sh" "$@" > "$test_log" 2>&1; then
    cat "$test_log"
    printf 'FAIL: %s\n' "$description" >&2
    exit 1
  fi
  printf 'PASS: %s\n' "$description"
}

expect_failure() {
  local description="$1" config_dir="$2"
  shift 2
  if XDG_CONFIG_HOME="$config_dir" /bin/bash "$REPO_ROOT/scripts/nvim.sh" "$@" > "$test_log" 2>&1; then
    printf 'FAIL: %s unexpectedly succeeded\n' "$description" >&2
    exit 1
  fi
  printf 'PASS: %s\n' "$description"
}

expect_success 'dry-run does not create missing directories' "$test_root/dry run" --dry-run
[[ ! -e "$test_root/dry run" ]]
expect_failure 'check reports missing configuration without creating it' "$test_root/missing" --check
[[ ! -e "$test_root/missing" ]]
expect_failure 'incompatible modes are rejected' "$test_root/missing" --check --dry-run

config_dir="$test_root/config with spaces"
expect_success 'fresh setup clones the configuration' "$config_dir"
[[ -f "$config_dir/nvim/init.lua" ]]
expect_success 'check validates the new checkout without starting nvim' "$config_dir" --check

git -C "$config_dir/nvim" checkout -qb local-work
printf '%s\n' '-- local modification' >> "$config_dir/nvim/init.lua"
printf '%s\n' 'untracked data' > "$config_dir/nvim/local.txt"
for origin in \
  https://github.com/yhshen93/astronvim_config.git \
  https://github.com/yhshen93/astronvim_config/ \
  git@github.com:yhshen93/astronvim_config.git \
  ssh://git@github.com/yhshen93/astronvim_config.git/; do
  git -C "$config_dir/nvim" remote set-url origin "$origin"
  expect_success "reuse equivalent origin: $origin" "$config_dir"
  [[ "$(git -C "$config_dir/nvim" branch --show-current)" == local-work ]]
  [[ "$(tail -n 1 "$config_dir/nvim/init.lua")" == '-- local modification' ]]
  [[ "$(cat "$config_dir/nvim/local.txt")" == 'untracked data' ]]
done

mkdir -p "$test_root/linked"
ln -s "$config_dir/nvim" "$test_root/linked/nvim"
expect_success 'reuse a symlink to the correct checkout' "$test_root/linked"
[[ -L "$test_root/linked/nvim" ]]

git -C "$config_dir/nvim" remote set-url origin https://github.com/other/nvim.git
expect_failure 'foreign origin is preserved and rejected' "$config_dir"
[[ "$(git -C "$config_dir/nvim" config --local --get remote.origin.url)" == https://github.com/other/nvim.git ]]
[[ "$(tail -n 1 "$config_dir/nvim/init.lua")" == '-- local modification' ]]

mkdir -p "$test_root/plain/nvim" "$test_root/dangling" "$test_root/file"
printf '%s\n' '-- existing' > "$test_root/plain/nvim/init.lua"
ln -s "$test_root/nonexistent" "$test_root/dangling/nvim"
printf '%s\n' 'keep me' > "$test_root/file/nvim"
expect_failure 'ordinary directories are preserved' "$test_root/plain"
[[ "$(cat "$test_root/plain/nvim/init.lua")" == '-- existing' ]]
expect_failure 'dangling symlinks are preserved' "$test_root/dangling"
[[ -L "$test_root/dangling/nvim" ]]
expect_failure 'ordinary files are preserved' "$test_root/file"
[[ "$(cat "$test_root/file/nvim")" == 'keep me' ]]

git init -q "$test_root/parent"
git -C "$test_root/parent" remote add origin https://github.com/yhshen93/astronvim_config.git
mkdir -p "$test_root/parent/nvim"
printf '%s\n' '-- subdirectory, not a checkout' > "$test_root/parent/nvim/init.lua"
expect_failure 'a subdirectory of another repository is rejected' "$test_root/parent"

printf '%s\n' 'All Neovim setup checks passed (offline).'
