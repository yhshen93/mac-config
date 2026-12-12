#!/bin/bash
# Exercise the real Zsh and Sheldon startup code without fetching plugins.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
test_root="$(mktemp -d "${TMPDIR:-/tmp}/mac-config-zsh-test.XXXXXX")"
trap 'rm -rf -- "$test_root"' EXIT
test_home="$test_root/test home"
mkdir -p "$test_home/.config/sheldon" "$test_home/bin" "$test_home/mise/shims"

# Use inline plugins only, with a small stand-in for history search.
config="$test_home/.config/sheldon/plugins.toml"
awk '/^\[plugins\./ { copy = /^\[plugins\.(compinit|ls-colors)\]/ }
     /^shell =/ || copy' "$REPO_ROOT/configs/sheldon/plugins.toml" > "$config"
cat >> "$config" <<'EOF'
[plugins.history]
inline = '''
history-substring-search-up() { :; }
history-substring-search-down() { :; }
zle -N history-substring-search-up
zle -N history-substring-search-down
'''
EOF

cat > "$test_home/bin/sheldon" <<'EOF'
#!/bin/sh
echo "$@" >> "$HOME/calls"
exec "$REAL_SHELDON" "$@"
EOF
cat > "$test_home/bin/fnm" <<'EOF'
#!/bin/sh
echo "export FNM_ARGS='$*'"
EOF
cat > "$test_home/bin/mise" <<'EOF'
#!/bin/sh
touch "$HOME/mise-invoked"
EOF
touch "$test_home/bin/eza"
chmod +x "$test_home/bin/"*
echo 'export LOCAL_LOADED=yes' > "$test_home/.zshrc.local"

startup() {
  env -i HOME="$test_home" TERM=xterm-256color PATH=/usr/bin:/bin \
    REAL_SHELDON="$(command -v sheldon)" REPO_ROOT="$REPO_ROOT" \
    MISE_DATA_DIR="$test_home/mise" /bin/zsh -fic '
      source "$REPO_ROOT/configs/zsh/zshenv"
      [[ $path[2] == "$MISE_DATA_DIR/shims" ]] || exit 1
      path=("$HOME/bin" /usr/bin /bin)
      source "$REPO_ROOT/configs/zsh/zshrc"
      [[ $FNM_ARGS == "env --use-on-cd --shell zsh" && $LOCAL_LOADED == yes ]] &&
        [[ ! -e "$HOME/mise-invoked" && $aliases[ll] == "eza -l --icons=auto" ]] &&
        [[ $(bindkey "^[[A") == *history-substring-search-up ]] &&
        [[ $(bindkey "^[OB") == *history-substring-search-down ]] &&
        [[ $(bindkey "^R") == *history-incremental-search-backward ]] &&
        (( $+functions[compdef] ))
    '
}

startup
dump="$test_home/.zcompdump-$(/bin/zsh -fc 'echo $ZSH_VERSION')"
cache="$test_home/.cache/mac-config/sheldon.zsh"
lock="$test_home/.local/share/sheldon/plugins.lock"
[[ -s "$cache" && -s "$lock" && -s "$dump.zwc" && -f "$dump.checked" ]]
startup
[[ "$(grep -c '^source$' "$test_home/calls")" == 1 ]]

touch -t 200001010000 "$dump.checked"
startup
[[ "$dump.checked" -nt "$dump" ]]
for file in "$config" "$lock"; do
  touch "$file"
  startup
done
[[ "$(grep -c '^source$' "$test_home/calls")" == 3 ]]
echo 'All Zsh startup checks passed (offline).'
