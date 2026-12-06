#!/usr/bin/env zsh
# bin/cargo-clone-target のテスト (docs/adr/0153)。使い方: zsh zsh/tests/cargo-clone-target.test.zsh
emulate -L zsh
setopt no_unset

local root=${0:A:h:h:h}
local cmd=$root/bin/cargo-clone-target
local work=$(mktemp -d "${TMPDIR:-/tmp}/cargo-clone-target-test.XXXXXX")
trap "command rm -rf -- ${(q)work}" EXIT

if [[ $(uname -s) != Darwin ]]; then
  export CARGO_CLONE_CP="cp -R"
fi

local -i failures=0
check() {
  if [[ $2 == $3 ]]; then
    print -r -- "PASS $1"
  else
    print -r -- "FAIL $1 expected=${(q+)3} actual=${(q+)2}"
    (( failures++ ))
  fi
}

local sig='Signature: 8a477f597d28d172789f06886806bc55'
local repo=$work/repo
git init -q "$repo"
print -r -- '[package]\nname = "demo"\nversion = "0.1.0"' > "$repo/Cargo.toml"
git -C "$repo" add Cargo.toml
git -C "$repo" -c user.name=t -c user.email=t@example.com commit -qm init

# メインの target を用意 (CACHEDIR.TAG, .cargo-lock, 非 Cargo ディレクトリ・symlink を含む)
mkdir -p "$repo/target/debug" "$repo/target/gitdir/.git"
print -r -- "$sig" > "$repo/target/CACHEDIR.TAG"
print -r -- '{"rustc":"1.100.0"}' > "$repo/target/.rustc_info.json"
print -r -- 'bin' > "$repo/target/debug/app"
: > "$repo/target/.cargo-lock"
: > "$repo/target/debug/.cargo-lock"
ln -s /tmp "$repo/target/sym"

# target 外の worktree と target 内の worktree を作成
local wt1=$work/wt1
local wt_inside=$repo/target/wt/nested
mkdir -p "$repo/target/wt"
git -C "$repo" worktree add -q -b b1 "$wt1"
git -C "$repo" worktree add -q -b b2 "$wt_inside"

# I1 & I2: 正常な複製 (.cargo-lock 除去、worktree / .git / symlink 除外)
local code=0
"$cmd" "$wt1" >/dev/null 2>"$work/err" || code=$?
check "ADR 0153 I1: linked worktree への複製が終了コード 0" "$code" "0"
check "ADR 0153 I1: 複製先 target と成果物が存在する" \
  "$([[ -f $wt1/target/CACHEDIR.TAG && -f $wt1/target/.rustc_info.json && -f $wt1/target/debug/app ]] && print yes)" "yes"
check "ADR 0153 I1: 複製先の .cargo-lock が削除されている" \
  "$([[ ! -e $wt1/target/.cargo-lock && ! -e $wt1/target/debug/.cargo-lock ]] && print yes)" "yes"
check "ADR 0153 I2: target 配下の worktree・.git・symlink を除外する" \
  "$([[ ! -e $wt1/target/wt && ! -e $wt1/target/gitdir && ! -e $wt1/target/sym ]] && print yes)" "yes"

# I3: 既に target がある worktree は上書きしない
print -r -- 'keep' > "$wt1/target/keep"
code=0
"$cmd" "$wt1" >/dev/null 2>&1 || code=$?
check "ADR 0153 I3: 既存 target がある場合は上書きせず終了コード 0" \
  "$code|$(<"$wt1/target/keep")" "0|keep"

# I3: 親の .cargo-lock をプロセスが開いている場合は複製しない
local wt_locked=$work/wt_locked
git -C "$repo" worktree add -q -b b_locked "$wt_locked"
local stub_lsof=$work/stub-lsof
cat > "$stub_lsof" <<'EOF'
#!/bin/sh
echo 99999
EOF
chmod +x "$stub_lsof"
code=0
CARGO_CLONE_LSOF="$stub_lsof" "$cmd" "$wt_locked" >/dev/null 2>"$work/err" || code=$?
check "ADR 0153 I3: 親がロック中の場合は複製せず終了コード 0" \
  "$code|$([[ ! -e $wt_locked/target ]] && print none)" "0|none"

# macOS 実 lsof でも開かれた .cargo-lock を検出できること
if [[ -x /usr/sbin/lsof ]]; then
  ( exec 9<"$repo/target/debug/.cargo-lock"; sleep 5 ) &
  local holder=$!
  sleep 0.2
  code=0
  "$cmd" "$wt_locked" >/dev/null 2>"$work/err" || code=$?
  kill "$holder" 2>/dev/null || true
  wait "$holder" 2>/dev/null || true
  check "ADR 0153 I3: 実 lsof でロック中の親からは複製しない" \
    "$code|$([[ ! -e $wt_locked/target ]] && print none)" "0|none"
fi

# I3: メイン checkout 自身には何もしない
code=0
"$cmd" "$repo" >/dev/null 2>&1 || code=$?
check "ADR 0153 I3: メイン checkout 自身は何もせず終了コード 0" "$code" "0"

# I3: Cargo.toml が無い worktree は複製しない
local wt_nocargo=$work/wt_nocargo
git -C "$repo" worktree add -q -b b_nocargo "$wt_nocargo"
command rm -f "$wt_nocargo/Cargo.toml"
code=0
"$cmd" "$wt_nocargo" >/dev/null 2>&1 || code=$?
check "ADR 0153 I3: Cargo.toml が無ければ複製せず終了コード 0" \
  "$code|$([[ ! -e $wt_nocargo/target ]] && print none)" "0|none"

# I3: 親 target に CACHEDIR.TAG が無ければ複製しない
local wt_notag=$work/wt_notag
git -C "$repo" worktree add -q -b b_notag "$wt_notag"
command rm -f "$repo/target/CACHEDIR.TAG"
code=0
"$cmd" "$wt_notag" >/dev/null 2>&1 || code=$?
check "ADR 0153 I3: 親に CACHEDIR.TAG が無ければ複製せず終了コード 0" \
  "$code|$([[ ! -e $wt_notag/target ]] && print none)" "0|none"
print -r -- "$sig" > "$repo/target/CACHEDIR.TAG"

# I4: 複製コマンド失敗時は対象 worktree に target も一時ディレクトリも残さず非 0
local wt_fail=$work/wt_fail
git -C "$repo" worktree add -q -b b_fail "$wt_fail"
local fail_cp=$work/fail-cp
cat > "$fail_cp" <<'EOF'
#!/bin/sh
exit 1
EOF
chmod +x "$fail_cp"
code=0
CARGO_CLONE_CP="$fail_cp" "$cmd" "$wt_fail" >/dev/null 2>&1 || code=$?
local leftover
leftover=$(ls -A "$wt_fail" | grep -E '^(target|\.target-clone\.)' || true)
check "ADR 0153 I4: 複製失敗時は非 0 で終了し残骸を残さない" \
  "$([[ $code -ne 0 && -z $leftover ]] && print ok)" "ok"

print
(( failures > 0 )) && { print "$failures failed"; exit 1 }
print "all passed"
