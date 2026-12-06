#!/usr/bin/env zsh
# bin/adr-guard-antigravity-hook と bin/prh-antigravity-hook のテスト (docs/adr/0151)
# 使い方: zsh zsh/tests/antigravity-hooks.test.zsh
emulate -L zsh
setopt no_unset

local root=${0:A:h:h:h}
local adr_hook=$root/bin/adr-guard-antigravity-hook
local prh_hook=$root/bin/prh-antigravity-hook

if (( ! $+commands[jq] )); then
  print "SKIP jq がありません"
  exit 0
fi

local work=$(mktemp -d "${TMPDIR:-/tmp}/antigravity-hooks-test.XXXXXX")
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

antigravity_json() {
  local tool_name=$1 file_path=$2 cwd=$3
  if [[ -n $file_path ]]; then
    jq -cn --arg t "$tool_name" --arg p "$file_path" --arg d "$cwd" \
      '{toolCall:{id:"call_1",name:$t,args:{Path:$p}},cwd:$d,hookEventName:"PreToolUse"}'
  else
    jq -cn --arg t "$tool_name" --arg d "$cwd" \
      '{toolCall:{id:"call_1",name:$t,args:{}},cwd:$d,hookEventName:"PreToolUse"}'
  fi
}

run_hook() {
  local bin=$1 json=$2 out err code
  out=$(print -r -- "$json" | "$bin" 2>"$work/err"); code=$?
  err=$(<"$work/err")
  print -r -- "$code|$out|$err"
}

# --- adr-guard-antigravity-hook ---
# ラッパー単体 (スタブの adr-guard で CI でも必ず検証する)
mkdir -p "$work/stub-bin" "$work/stub-bin-clean"
for c in jq cat mktemp rm dirname; do
  (( $+commands[$c] )) && ln -s "${commands[$c]}" "$work/stub-bin/$c"
done
cat > "$work/stub-bin/adr-guard" <<'EOF'
#!/bin/sh
input=$(cat)
file=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty')
case $file in
*/docs/adr/0001-committed.md)
  printf '%s\n' "コミット済みのADRは変更できません: $file" >&2
  exit 2
  ;;
*)
  exit 0
  ;;
esac
EOF
chmod +x "$work/stub-bin/adr-guard"

local r out code
r=$(PATH="$work/stub-bin" run_hook "$adr_hook" "$(antigravity_json edit_file "$work/repo/docs/adr/0001-committed.md" "$work/repo")")
code=${r%%|*}
out=${${r#*|}%%|*}
check "ADR 0151 I1: 拒否対象(絶対パス)で終了コード 0" "$code" "0"
check "ADR 0151 I1: 拒否対象(絶対パス)で decision が deny" "$(print -r -- "$out" | jq -r '.decision // empty')" "deny"
check "ADR 0151 I1: 拒否対象(絶対パス)で reason に理由を含む" "$([[ $(print -r -- "$out" | jq -r '.reason // empty') == *"コミット済みのADR"* ]] && print yes)" "yes"

r=$(PATH="$work/stub-bin" run_hook "$adr_hook" "$(antigravity_json write_file "docs/adr/0001-committed.md" "$work/repo")")
code=${r%%|*}
out=${${r#*|}%%|*}
check "ADR 0151 I1: 拒否対象(相対パス + cwd)で終了コード 0" "$code" "0"
check "ADR 0151 I1: 拒否対象(相対パス + cwd)で decision が deny" "$(print -r -- "$out" | jq -r '.decision // empty')" "deny"

r=$(PATH="$work/stub-bin" run_hook "$adr_hook" "$(antigravity_json write_file "$work/repo/docs/adr/0002-new.md" "$work/repo")")
check "ADR 0151 I2: 許可対象(新規 ADR)で allow を返す" "$r" '0|{"decision":"allow"}|'

r=$(PATH="$work/stub-bin" run_hook "$adr_hook" "$(antigravity_json edit_file "" "$work/repo")")
check "ADR 0151 I2: Path が空の入力で allow を返す" "$r" '0|{"decision":"allow"}|'

# 実 adr-guard がある環境での結合テスト
if (( $+commands[adr-guard] )); then
  local repo=$work/real-repo
  mkdir -p "$repo/docs/adr"
  git init -q "$repo"
  print -rn -- $'# ADR 0001: test\n\nStatus: accepted\n' > "$repo/docs/adr/0001-test.md"
  git -C "$repo" add docs/adr/0001-test.md
  git -C "$repo" -c user.name=t -c user.email=t@example.com commit -qm init

  r=$(cd /tmp && run_hook "$adr_hook" "$(antigravity_json edit_file "$repo/docs/adr/0001-test.md" "$repo")")
  code=${r%%|*}
  out=${${r#*|}%%|*}
  check "ADR 0151 I1: 実 adr-guard でコミット済み ADR が deny になる" "$code|$(print -r -- "$out" | jq -r '.decision // empty')" "0|deny"

  r=$(cd /tmp && run_hook "$adr_hook" "$(antigravity_json edit_file "$repo/docs/adr/0001-test.md" "")")
  code=${r%%|*}
  out=${${r#*|}%%|*}
  check "ADR 0151 I1: 実 adr-guard で cwd 空・リポジトリ外作業ディレクトリでも deny になる" "$code|$(print -r -- "$out" | jq -r '.decision // empty')" "0|deny"

  # ADR 0152: Status 行だけの編集・書き込みは allow、本文変更は deny
  local status_edit_json
  status_edit_json=$(jq -cn --arg p "$repo/docs/adr/0001-test.md" --arg d "$repo" \
    '{toolCall:{id:"call_s1",name:"edit_file",args:{Path:$p,Target:"Status: accepted",Replacement:"Status: deprecated"}},cwd:$d,hookEventName:"PreToolUse"}')
  r=$(cd /tmp && run_hook "$adr_hook" "$status_edit_json")
  check "ADR 0152 I2: edit_file で Status 行だけの変更は allow になる" "$r" '0|{"decision":"allow"}|'

  local body_edit_json
  body_edit_json=$(jq -cn --arg p "$repo/docs/adr/0001-test.md" --arg d "$repo" \
    '{toolCall:{id:"call_s2",name:"edit_file",args:{Path:$p,Target:"# ADR 0001: test",Replacement:"# ADR 0001: changed"}},cwd:$d,hookEventName:"PreToolUse"}')
  r=$(cd /tmp && run_hook "$adr_hook" "$body_edit_json")
  check "ADR 0152 I1: edit_file で本文変更は deny になる" "${r%%|*}|$(print -r -- "${${r#*|}%%|*}" | jq -r '.decision // empty')" "0|deny"

  local multi_edit_json
  multi_edit_json=$(jq -cn --arg p "$repo/docs/adr/0001-test.md" --arg d "$repo" \
    '{toolCall:{id:"call_s3",name:"edit_file",args:{Path:$p,Edits:[{Target:"Status: accepted",Replacement:"Status: deprecated"}]}},cwd:$d,hookEventName:"PreToolUse"}')
  r=$(cd /tmp && run_hook "$adr_hook" "$multi_edit_json")
  check "ADR 0152 I2: edit_file(Edits) で Status 行だけの変更は allow になる" "$r" '0|{"decision":"allow"}|'

  local status_write_json
  status_write_json=$(jq -cn --arg p "$repo/docs/adr/0001-test.md" --arg d "$repo" \
    --arg c $'# ADR 0001: test\n\nStatus: deprecated\n' \
    '{toolCall:{id:"call_s4",name:"write_file",args:{Path:$p,Content:$c,Overwrite:true}},cwd:$d,hookEventName:"PreToolUse"}')
  r=$(cd /tmp && run_hook "$adr_hook" "$status_write_json")
  check "ADR 0152 I2: write_file(Content) で Status 行だけの変更は allow になる" "$r" '0|{"decision":"allow"}|'

  r=$(run_hook "$adr_hook" "$(antigravity_json write_file "docs/adr/0002-new.md" "$repo")")
  check "ADR 0151 I2: 実 adr-guard で新規 ADR が allow になる" "$r" '0|{"decision":"allow"}|'

  r=$(run_hook "$adr_hook" "$(antigravity_json write_file "README.md" "$repo")")
  check "ADR 0151 I2: 実 adr-guard で通常ファイルが allow になる" "$r" '0|{"decision":"allow"}|'
fi

# --- prh-antigravity-hook ---
local prh_bin=${commands[prh]:-$HOME/.local/share/mise/shims/prh}
if [[ -x $prh_bin ]] && (( $+commands[gawk] )); then
  cat > "$work/rules.yml" <<'EOF'
version: 1
rules:
  - expected: ウィンドウ
    pattern: /窓(?!口)/
EOF
  export PRH_CLAUDE_RULES=$work/rules.yml

  mkdir -p "$work/docs"
  print -r -- '窓を開く。' > "$work/docs/hit.md"
  print -r -- 'ウィンドウを開く。' > "$work/docs/clean.md"
  print -r -- '窓を開く。' > "$work/docs/hit.txt"

  r=$(run_hook "$prh_hook" "$(antigravity_json write_file "$work/docs/hit.md" "$work")")
  code=${r%%|*}
  out=${${r#*|}%%|*}
  local msg=$(print -r -- "$out" | jq -r '.overwriteResult // empty')
  check "ADR 0151 I3: 当たる .md(絶対パス)で終了コード 0" "$code" "0"
  check "ADR 0151 I3: overwriteResult にファイル名と指摘を含む" \
    "$([[ $msg == *"$work/docs/hit.md"* && $msg == *"窓 → ウィンドウ"* ]] && print yes)" "yes"

  r=$(run_hook "$prh_hook" "$(antigravity_json edit_file "docs/hit.md" "$work")")
  code=${r%%|*}
  out=${${r#*|}%%|*}
  msg=$(print -r -- "$out" | jq -r '.overwriteResult // empty')
  check "ADR 0151 I3: 当たる .md(相対パス + cwd)で overwriteResult を返す" \
    "$code|$([[ $msg == *"窓 → ウィンドウ"* ]] && print yes)" "0|yes"

  r=$(run_hook "$prh_hook" "$(antigravity_json write_file "$work/docs/clean.md" "$work")")
  check "ADR 0151 I4: 当たらない .md で {} を返す" "$r" '0|{}|'

  r=$(run_hook "$prh_hook" "$(antigravity_json write_file "$work/docs/hit.txt" "$work")")
  check "ADR 0151 I4: .md 以外で {} を返す" "$r" '0|{}|'

  r=$(run_hook "$prh_hook" "$(antigravity_json write_file "$work/docs/missing.md" "$work")")
  check "ADR 0151 I4: 存在しないファイルで {} を返す" "$r" '0|{}|'

  r=$(run_hook "$prh_hook" "$(antigravity_json write_file "" "$work")")
  check "ADR 0151 I4: Path が空の入力で {} を返す" "$r" '0|{}|'
fi

print
(( failures > 0 )) && { print "$failures failed"; exit 1 }
print "all passed"
