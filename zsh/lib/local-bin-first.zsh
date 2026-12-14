# ~/.local/bin を、PATH の最初の mise のディレクトリの直前に置く (docs/adr/0164, docs/adr/0165)。
# mise のフックは、最初のプロンプトの前にも mise の shim を PATH の先頭へ足すので、一度だけ並べ替えても戻される。
# そのため precmd と chpwd のたびに戻す。direnv が足したものは mise の前に残り、~/.local/bin より前に入る。
# mise のディレクトリが PATH に無ければ末尾に置く。mise activate の後で読む。
_local_bin_first() {
  local lb=$HOME/.local/bin
  local mise_dir=${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/
  local -a rest=(${path:#$lb})
  local -i i=${rest[(i)${mise_dir}*]}
  path=("${rest[@]:0:$((i - 1))}" "$lb" "${rest[@]:$((i - 1))}")
}

(( ${precmd_functions[(I)_local_bin_first]} )) || precmd_functions+=(_local_bin_first)
(( ${chpwd_functions[(I)_local_bin_first]} )) || chpwd_functions+=(_local_bin_first)
_local_bin_first
