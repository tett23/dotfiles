#!/usr/bin/env zsh
# install.sh の install_worktree_cleaner のテスト (docs/adr/0154)。使い方: zsh zsh/tests/install.test.zsh
emulate -L zsh
setopt no_unset

local root=${0:A:h:h:h}
local work=$(mktemp -d "${TMPDIR:-/tmp}/install-test.XXXXXX")
trap "command rm -rf -- ${(q)work}" EXIT

local -i failures=0
check() {
  if [[ $2 == $3 ]]; then
    print -r -- "PASS $1"
  else
    print -r -- "FAIL $1 expected=${(q+)3} actual=${(q+)2}"
    (( failures++ ))
  fi
}

mkdir -p "$work/bin" "$work/home"
for c in mkdir id; do
  (( $+commands[$c] )) && ln -s "${commands[$c]}" "$work/bin/$c"
done

# 偽の mise。exec -- cargo install ... を記録し、成功時は偽バイナリを作る
cat > "$work/bin/mise" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "$FAKE_LOG"
[ "${FAKE_FAIL:-0}" = 1 ] && exit 1
mkdir -p "$HOME/.local/bin"
printf '#!/bin/sh\necho fake-worktree-cleaner\n' > "$HOME/.local/bin/worktree-cleaner"
chmod +x "$HOME/.local/bin/worktree-cleaner"
EOF
chmod +x "$work/bin/mise"

run_install_wc() {
  local p=$1 home_dir=$2 fail=${3:-0} out code=0
  out=$(HOME="$home_dir" PATH="$p" DOTFILES_INSTALL_TEST=1 FAKE_LOG="$work/log" FAKE_FAIL="$fail" \
    WORKTREE_CLEANER_REPO="https://example.com/worktree-cleaner.git" \
    /bin/sh -c '. "$1" && ensure_nix_in_path() { :; } && install_worktree_cleaner' _ "$root/install.sh" 2>&1) || code=$?
  print -r -- "$code|$out"
}

# I1: 未導入かつ mise あり → 1 回だけ実行して導入する
: > "$work/log"
local r
r=$(run_install_wc "$work/bin:/usr/bin:/bin" "$work/home" 0)
check "ADR 0154 I1: 未導入時は終了コード 0" "${r%%|*}" "0"
check "ADR 0154 I1: cargo install を 1 回呼ぶ" "$(grep -c 'exec -- cargo install --git https://example.com/worktree-cleaner.git --locked --root ' "$work/log")" "1"
check "ADR 0154 I1: ~/.local/bin/worktree-cleaner が配置される" "$([[ -x $work/home/.local/bin/worktree-cleaner ]] && print yes)" "yes"

# I2: 導入済みの状態で再実行 → mise を呼ばずスキップ (冪等)
: > "$work/log"
r=$(run_install_wc "$work/bin:/usr/bin:/bin" "$work/home" 0)
check "ADR 0154 I2: 導入済み再実行は終了コード 0" "${r%%|*}" "0"
check "ADR 0154 I2: 導入済み再実行では mise を呼ばない" "$(wc -l < "$work/log" | tr -d ' ')" "0"

# I3: mise が無い環境 → 警告を出して終了コード 0
mkdir -p "$work/home_nomise" "$work/empty_bin"
ln -s "${commands[mkdir]}" "$work/empty_bin/mkdir"
ln -s "${commands[id]}" "$work/empty_bin/id"
: > "$work/log"
r=$(run_install_wc "$work/empty_bin:/usr/bin:/bin" "$work/home_nomise" 0)
check "ADR 0154 I3: mise 無しでも警告を出して終了コード 0" "${r%%|*}|$([[ $r == *mise\ が見つからない* ]] && print warn)" "0|warn"

# I3: cargo install が失敗しても警告を出して終了コード 0
mkdir -p "$work/home_fail"
: > "$work/log"
r=$(run_install_wc "$work/bin:/usr/bin:/bin" "$work/home_fail" 1)
check "ADR 0154 I3: インストール失敗時も警告を出して終了コード 0" "${r%%|*}|$([[ $r == *入れられませんでした* ]] && print warn)" "0|warn"

print
(( failures > 0 )) && { print "$failures failed"; exit 1 }
print "all passed"
