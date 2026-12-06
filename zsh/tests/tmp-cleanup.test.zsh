#!/usr/bin/env zsh
# bin/tmp-cleanup のテスト (docs/adr/0155)。使い方: zsh zsh/tests/tmp-cleanup.test.zsh
emulate -L zsh
setopt no_unset

local root=${0:A:h:h:h}
local cmd=$root/bin/tmp-cleanup
local work=$(mktemp -d "${TMPDIR:-/tmp}/tmp-cleanup-test.XXXXXX")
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

# 指定した秒数だけ前の mtime にする (macOS / Linux 共通)
set_age_hours() {
  local hours=$1 target=$2
  /usr/bin/perl -e 'my $t = time() - $ARGV[0] * 3600; utime($t, $t, $ARGV[1]) or die $!' "$hours" "$target"
}

local scope=$work/scope
mkdir -p "$scope"
scope=$(cd -P -- "$scope" && pwd -P)

# 1. 古い通常ファイルと古いディレクトリ (4日=96時間前、中に読み取り専用ファイルあり)
print -r -- 'old' > "$scope/old-file"
mkdir -p "$scope/old-dir/sub"
print -r -- 'ro' > "$scope/old-dir/sub/ro"
chmod 444 "$scope/old-dir/sub/ro"
set_age_hours 96 "$scope/old-file"
set_age_hours 96 "$scope/old-dir/sub/ro"
set_age_hours 96 "$scope/old-dir/sub"
set_age_hours 96 "$scope/old-dir"

# 2. 新しいファイル (1日=24時間前)
print -r -- 'new' > "$scope/new-file"
set_age_hours 24 "$scope/new-file"

# 3. 親ディレクトリは4日前だが中身が1日前のディレクトリ
mkdir -p "$scope/mixed-dir"
print -r -- 'recent' > "$scope/mixed-dir/recent"
set_age_hours 24 "$scope/mixed-dir/recent"
set_age_hours 96 "$scope/mixed-dir"

# 4. トップレベルの symlink と FIFO、および配下に symlink / FIFO を持つ古いディレクトリ
ln -s "$scope/missing-target" "$scope/top-link"
touch -h -t 202001010000 "$scope/top-link" 2>/dev/null || true

mkfifo "$scope/top-fifo"
set_age_hours 96 "$scope/top-fifo"

mkdir -p "$scope/dir-with-link"
ln -s /tmp "$scope/dir-with-link/l"
set_age_hours 96 "$scope/dir-with-link"

mkdir -p "$scope/dir-with-fifo"
mkfifo "$scope/dir-with-fifo/p"
set_age_hours 96 "$scope/dir-with-fifo/p"
set_age_hours 96 "$scope/dir-with-fifo"

# 5. UNIX ドメインソケットを含むディレクトリ (python3 があれば作成。パス長上限を避けるため chdir して bind)
local has_sock=0
if (( $+commands[python3] )); then
  mkdir -p "$scope/dir-with-sock"
  python3 -c 'import os,socket,sys; os.chdir(sys.argv[1]); s=socket.socket(socket.AF_UNIX); s.bind("s.sock")' "$scope/dir-with-sock" 2>/dev/null && has_sock=1
  if (( has_sock )); then
    set_age_hours 96 "$scope/dir-with-sock/s.sock"
    set_age_hours 96 "$scope/dir-with-sock"
  fi
fi

# 6. 古いが lsof 上使用中のファイルとディレクトリ
print -r -- 'in-use' > "$scope/open-file"
set_age_hours 96 "$scope/open-file"
mkdir -p "$scope/open-dir"
print -r -- 'in-use' > "$scope/open-dir/f"
set_age_hours 96 "$scope/open-dir/f"
set_age_hours 96 "$scope/open-dir"

# スタブ lsof (-F0n 形式)
local stub_lsof=$work/stub-lsof
cat > "$stub_lsof" <<EOF
#!/bin/sh
printf 'p123\0n%s\0n%s\0' "$scope/open-file" "$scope/open-dir/f"
EOF
chmod +x "$stub_lsof"

# I1: プレビュー (--apply なし) では何も削除されない
local out code=0
out=$(TMP_CLEANUP_LSOF="$stub_lsof" "$cmd" "$scope" 2>"$work/err") || code=$?
check "ADR 0155 I1: プレビューは終了コード 0" "$code" "0"
check "ADR 0155 I1: プレビューは old-file と old-dir を候補に出す" \
  "$([[ $out == *"candidate"$'\t'"$scope/old-file"* && $out == *"candidate"$'\t'"$scope/old-dir"* ]] && print yes)" "yes"
check "ADR 0155 I1: プレビューで old-file と old-dir が残っている" \
  "$([[ -f $scope/old-file && -d $scope/old-dir ]] && print yes)" "yes"

# I2 & I3: --apply で安全な古い項目だけ削除し、新しい・混在・symlink・FIFO・socket・使用中を保持する
code=0
TMP_CLEANUP_LSOF="$stub_lsof" "$cmd" --apply "$scope" >/dev/null 2>"$work/err" || code=$?
check "ADR 0155 I2: --apply は終了コード 0" "$code" "0"
check "ADR 0155 I2: old-file と old-dir が削除される" \
  "$([[ ! -e $scope/old-file && ! -e $scope/old-dir ]] && print yes)" "yes"
check "ADR 0155 I2: new-file と mixed-dir が保持される" \
  "$([[ -f $scope/new-file && -f $scope/mixed-dir/recent ]] && print yes)" "yes"
check "ADR 0155 I3: top-link, top-fifo, dir-with-link, dir-with-fifo が保持される" \
  "$([[ -L $scope/top-link && -p $scope/top-fifo && -d $scope/dir-with-link && -d $scope/dir-with-fifo ]] && print yes)" "yes"
if (( has_sock )); then
  check "ADR 0155 I3: dir-with-sock が保持される" "$([[ -S $scope/dir-with-sock/s.sock ]] && print yes)" "yes"
fi
check "ADR 0155 I3: lsof で使用中の open-file と open-dir が保持される" \
  "$([[ -f $scope/open-file && -f $scope/open-dir/f ]] && print yes)" "yes"

# 実 lsof でも開かれているファイルが保持されること (macOS)
if [[ -x /usr/sbin/lsof ]]; then
  print -r -- 'real-open' > "$scope/real-open-file"
  set_age_hours 96 "$scope/real-open-file"
  ( exec 9<"$scope/real-open-file"; sleep 5 ) &
  local holder=$!
  sleep 0.2
  code=0
  "$cmd" --apply "$scope" >/dev/null 2>"$work/err" || code=$?
  kill "$holder" 2>/dev/null || true
  wait "$holder" 2>/dev/null || true
  check "ADR 0155 I3: 実 lsof で使用中のファイルが保持される" "$code|$([[ -f $scope/real-open-file ]] && print yes)" "0|yes"
fi

# I4: ルート / 指定や不正 --min-days や lsof 失敗時は非 0 で何も消さない
print -r -- 'keep-on-err' > "$scope/err-file"
set_age_hours 96 "$scope/err-file"

code=0
"$cmd" --apply / >/dev/null 2>&1 || code=$?
check "ADR 0155 I4: 対象に / を渡すと非 0" "$([[ $code -ne 0 ]] && print nonzero)" "nonzero"

code=0
"$cmd" --apply --min-days abc "$scope" >/dev/null 2>&1 || code=$?
check "ADR 0155 I4: --min-days 不正値で非 0 かつ保持" "$([[ $code -ne 0 && -f $scope/err-file ]] && print ok)" "ok"

local fail_lsof=$work/fail-lsof
cat > "$fail_lsof" <<'EOF'
#!/bin/sh
exit 1
EOF
chmod +x "$fail_lsof"
code=0
TMP_CLEANUP_LSOF="$fail_lsof" "$cmd" --apply "$scope" >/dev/null 2>&1 || code=$?
check "ADR 0155 I4: lsof 失敗時は非 0 かつ削除しない" "$([[ $code -ne 0 && -f $scope/err-file ]] && print ok)" "ok"

print
(( failures > 0 )) && { print "$failures failed"; exit 1 }
print "all passed"
