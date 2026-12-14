#!/usr/bin/env zsh
# zsh/lib/local-bin-first.zsh のテスト (docs/adr/0164, docs/adr/0165)。使い方: zsh zsh/tests/local-bin-first.test.zsh
emulate -L zsh
setopt no_unset

local root=${0:A:h:h:h}
local lib=$root/zsh/lib/local-bin-first.zsh
local zsh_bin=$(whence -p zsh)
local work=$(mktemp -d "${TMPDIR:-/tmp}/local-bin-first-test.XXXXXX")
trap "command rm -r -- ${(q)work}" EXIT

local -i failures=0
check() {
  if [[ $2 == $3 ]]; then print -r -- "PASS $1"; else print -r -- "FAIL $1 expected=$3 actual=$2"; (( failures++ )); fi
}

local L=$work/.local/bin
local M=$work/.local/share/mise/shims
local M2=$work/.local/share/mise/installs/node/bin

# $1: 名前, $2: 動かす前の PATH, $3: 期待する PATH, $4: MISE_DATA_DIR (省略可)
run_fn() {
  local actual
  actual=$(env -u MISE_DATA_DIR -u XDG_DATA_HOME HOME=$work ${4:+MISE_DATA_DIR=$4} $zsh_bin -c \
    'source "$1"; PATH=$2; _local_bin_first; print -r -- "$PATH"' _ $lib "$2" 2>&1)
  check "ADR 0165 I1, I2, I3: $1" "$actual" "$3"
}

run_fn "空" "" "$L"
run_fn "L だけ" "$L" "$L"
run_fn "mise のディレクトリが無い" "/a:/b" "/a:/b:$L"
run_fn "M が先頭" "$M:/a:$L" "$L:$M:/a"
run_fn "direnv のものが mise の前" "/d:$M:/a:$L" "/d:$L:$M:/a"
run_fn "すでに正しい位置" "/d:$L:$M" "/d:$L:$M"
run_fn "L が二つ" "$L:/d:$M:$L" "/d:$L:$M"
run_fn "mise のディレクトリが二つ" "$M:/a:$M2" "$L:$M:/a:$M2"
run_fn "MISE_DATA_DIR=/x で /x/shims がある" "/a:/x/shims" "/a:$L:/x/shims" /x

# $1: 名前, $2: 読む回数
run_hook() {
  local actual
  actual=$(env -u MISE_DATA_DIR -u XDG_DATA_HOME HOME=$work $zsh_bin -c \
    'for i in {1..$2}; do source "$1"; done; local -a p=(${(M)precmd_functions:#_local_bin_first}) c=(${(M)chpwd_functions:#_local_bin_first}); print -r -- "${#p} ${#c}"' _ $lib "$2" 2>&1)
  check "ADR 0165 I4: $1" "$actual" "1 1"
}
run_hook "ファイルを一度読む" 1
run_hook "ファイルを二度読む" 2

() {
  local actual
  actual=$(env -u MISE_DATA_DIR -u XDG_DATA_HOME HOME=$work PATH="$M:/a" $zsh_bin -c \
    'source "$1"; print -r -- "$PATH"' _ $lib 2>&1)
  check "ADR 0165 I5: M:/a で読む" "$actual" "$L:$M:/a"
}

(( failures == 0 )) || { print -r -- "$failures failed"; exit 1 }
