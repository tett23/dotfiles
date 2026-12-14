# ADR 0165: `~/.local/bin` をプロンプトと `cd` のたびに mise の前へ戻す

Status: accepted-pending

## 文脈

[ADR 0164](0164-local-bin-before-mise.md) は、対話シェルの PATH で `~/.local/bin` を mise より前に置くと決めた。
その方法として、`zsh/zshrc` の `mise activate` の次の行で一度だけ `~/.local/bin` を PATH の先頭に移すと決めた。
[ADR 0164](0164-local-bin-before-mise.md) は、mise が `mise activate` の後に先頭へ足した項目を上書きしないことを、その方法の根拠にしていた。

しかし、新しく開いた対話シェルでは、この方法で `~/.local/bin` が mise より前に残らなかった。
最初のプロンプトの前に動く mise のフックの出力に、mise の shim のディレクトリを先頭にした PATH を設定する行が含まれていた。
mise がその行を出す理由は未確認である。
[ADR 0164](0164-local-bin-before-mise.md) の調べは、mise のフック (`mise hook-env`) を手で一回動かしただけで、新しいシェルの起動から最初のプロンプトまでの流れを確かめていなかった。

そのため、mise のフックが動いた後に毎回 `~/.local/bin` を mise の前へ戻す方法に変える。
`~/.local/bin` を mise より前に置き、direnv が足したものはさらに前に置くという [ADR 0164](0164-local-bin-before-mise.md) の決定は変えない。

## 調査した事項

### 調べ方

調べには、端末を持つ本物の対話シェルを使った。
一時ディレクトリを `ZDOTDIR` にし、その `.zshenv` で `~/.zshenv` を読んでから `ZDOTDIR` と `DOTFILES` を設定し直し、`.zshrc` で `$DOTFILES/zsh/zshrc` を読む。
そのシェルを `script -q <ログ> zsh -i` で起こし、標準入力から次のコマンドを渡した。
`XA1`、`XA2`、`XA3` の行は、受けいれ条件の A1、A2、A3 に対応する。

```zsh
echo XA0 ${path[1]}
echo XA1 $(which adr-guard)
cd ~/dotfiles
cd ~
echo XA2 $(which adr-guard)
echo XA3 $(which node)
```

### 前の方法 ([ADR 0164](0164-local-bin-before-mise.md)) の結果

`DOTFILES` を [ADR 0164](0164-local-bin-before-mise.md) の実装のコミット (`6d8146d`。`mise activate` の次の行で一度だけ並べ替えるもの) にすると、結果は次のとおりだった。

```text
XA0 /Users/tett23/.local/share/mise/shims
XA1 /Users/tett23/.local/share/mise/shims/adr-guard
XA2 /Users/tett23/.local/share/mise/shims/adr-guard
XA3 /Users/tett23/.local/share/mise/shims/node
```

`DOTFILES` を今の master の `zsh/zshrc` にしても、PATH の先頭は同じく `/Users/tett23/.local/share/mise/shims` だった。

mise のフックの出力は、同じ起動の手順で `zshrc` を読んだシェルで `mise hook-env -s zsh --reason precmd` を動かして見た。
出力には `export PATH=` の行が二つあった。
一つ目は `~/.local/bin` を先頭にした PATH、二つ目は `/Users/tett23/.local/share/mise/shims` を先頭にした PATH だった。

### フックで戻す方法の結果

`zsh/zshrc` の後に、`~/.local/bin` を mise の最初のディレクトリの直前へ移す関数を定義し、`precmd_functions` と `chpwd_functions` の末尾に足した。
mise のディレクトリは、`${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}` の下にあるものとした。

```zsh
_local_bin_first() {
  local lb=$HOME/.local/bin m=${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}
  local -a rest=(${path:#$lb})
  local -i i=${rest[(i)$m/*]}
  path=(${rest[1,i-1]} $lb ${rest[i,-1]})
}
precmd_functions+=(_local_bin_first); chpwd_functions+=(_local_bin_first)
```

結果は次のとおりだった。

```text
XA1 /Users/tett23/.local/bin/adr-guard
XA2 /Users/tett23/.local/bin/adr-guard
XA3 /Users/tett23/.local/share/mise/shims/node
```

関数を足したときのフックの並びは、次のとおりだった。
足した関数は、どちらの配列でも mise のフックの後に動く。

```text
precmd_functions: _direnv_hook __git_prompt_update _mise_hook_precmd _command_time_precmd _tmux_osc7_report _lbf _zsh_autosuggest_start
chpwd_functions:  _direnv_hook _mise_hook_chpwd _tmux_osc7_report _lbf @zinit-scheduler
```

この並びは、同じ関数を `_lbf` という名前で足した試しのときのものである。

### direnv が足したディレクトリの位置

`.envrc` に `PATH_add /tmp/direnvtest` を書いたディレクトリに `cd` したときの PATH の先頭の三つは、次のとおりだった。

| `zshrc` | PATH の先頭の三つ |
| --- | --- |
| 今の master | `/tmp/direnvtest`、`~/.local/share/mise/shims`、`~/.local/bin` |
| `~/.local/bin` を PATH の先頭へ移す関数を足したもの | `~/.local/bin`、`/tmp/direnvtest`、`~/.local/share/mise/shims` |
| 上の `_local_bin_first` を足したもの | `/tmp/direnvtest`、`~/.local/bin`、`~/.local/share/mise/shims` |

PATH の先頭へ移す関数では、direnv が足したものが `~/.local/bin` の後ろに回った。
mise の最初のディレクトリの直前へ移す関数では、direnv が足したものは `~/.local/bin` より前に残った。

## 実装すること

`zsh/lib/local-bin-first.zsh` は、関数 `_local_bin_first` を定義する。
`_local_bin_first` は、PATH から `$HOME/.local/bin` を除き、残りの並びで最初の mise のディレクトリの直前に `$HOME/.local/bin` を一つ置く。
mise のディレクトリは、`${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/` で始まる項目とする。
mise のディレクトリが無ければ、`$HOME/.local/bin` を末尾に置く。

`zsh/lib/local-bin-first.zsh` は、`_local_bin_first` を `precmd_functions` と `chpwd_functions` の末尾に足す。
どちらの配列にも、すでに `_local_bin_first` があれば足さない。
読んだときにも、`_local_bin_first` を一度動かす。
`zsh/zshrc` は、[ADR 0164](0164-local-bin-before-mise.md) のとおり `mise activate` の次の行でこのファイルを読むので、`_local_bin_first` は mise のフックより後に動く。

この変更は、[ADR 0164](0164-local-bin-before-mise.md) の次の部分を変える。

- 「調査した事項」の、mise が `mise activate` の後に先頭へ足した項目を上書きしないという記述と、direnv が `.envrc` で足したディレクトリを `~/.local/bin` より前に入れたという記述。どちらも、新しいシェルでの流れを確かめていない。
- 「実装すること」の、`mise activate` の次の行で一度だけ `~/.local/bin` を PATH の先頭に移す方法。
- 「不変条件」の I1、I2、I3。`~/.local/bin` を置く位置を、PATH の先頭から mise の最初のディレクトリの直前に変えるためである。
- 「受けいれ条件」の A2 と A3 の文言。この ADR の A2 と A3 で置き換える。

[ADR 0164](0164-local-bin-before-mise.md) の「実装しないこと」の、direnv が足したものは `~/.local/bin` より前に入るという記述は変えない。
この ADR の方法で、その記述が新しいシェルでも成り立つ。

次の注釈を、mise のフックの後に戻すことが分かる書き方に直す。

- `zsh/lib/local-bin-first.zsh` の先頭の注釈。
- `zsh/zshrc` の、`local-bin-first.zsh` を読む行の注釈。
- `zsh/zshrc` の末尾の、`~/.local/bin/env` を読み込まない理由の注釈。
- `zsh/exports.sh` の、PATH の優先順位の注釈。

`docs/specifications.md` の PATH の優先順位の項目に、`~/.local/bin` はプロンプトの前と `cd` の後に mise の前へ戻すことを書き、この ADR へのリンクを付ける。

## 実装しないこと

- PATH の優先順位は変えない。[ADR 0164](0164-local-bin-before-mise.md) の「`~/.local/bin` → mise → `~/bin` → home-manager → Nix 本体 → システム」のままである。
- mise の設定 (`activate_aggressive` など) と mise のフックは変えない。
- `~/.local/bin` の中身は変えない。
- PATH の項目は文字列として比べる。末尾にスラッシュの付いた `$HOME/.local/bin/` などの別の書き方は、`$HOME/.local/bin` と同じものとして扱わない。

## 不変条件

ここで「mise のディレクトリ」は、`${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/` で始まる PATH の項目を指す。
「動かす前の並び」は、`_local_bin_first` を動かす直前の PATH を指す。

- I1: `_local_bin_first` を動かした後の PATH には、`$HOME/.local/bin` がちょうど一つだけある。
- I2: `_local_bin_first` を動かした後の PATH から `$HOME/.local/bin` を除いた並びは、動かす前の並びから `$HOME/.local/bin` を除いた並びと同じである。
- I3: 動かす前の並びに mise のディレクトリがあれば、動かした後の PATH で `$HOME/.local/bin` は最初の mise のディレクトリの直前にある。無ければ、`$HOME/.local/bin` は末尾にある。
- I4: `zsh/lib/local-bin-first.zsh` を読んだ後、`precmd_functions` と `chpwd_functions` のそれぞれに、`_local_bin_first` がちょうど一つだけある。二度読んでも同じである。
- I5: `zsh/lib/local-bin-first.zsh` を読んだ後の PATH は、読む前の PATH に `_local_bin_first` を動かしたものと同じである。

境界の入力の表では、`M` は mise のディレクトリの例 (`$HOME/.local/share/mise/shims`)、`L` は `$HOME/.local/bin` を表す。

| 入力 (動かす前の PATH) | 期待 (動かした後の PATH) | 不変条件 |
| --- | --- | --- |
| 空 | `L` | I1, I2, I3 |
| `L` だけ | `L` | I1, I2, I3 |
| mise のディレクトリが無い (`/a:/b`) | `/a:/b:L` | I1, I2, I3 |
| `M` が先頭 (`M:/a:L`) | `L:M:/a` | I1, I2, I3 |
| direnv のものが mise の前 (`/d:M:/a:L`) | `/d:L:M:/a` | I1, I2, I3 |
| すでに正しい位置 (`/d:L:M`) | `/d:L:M` | I1, I2, I3 |
| `L` が二つ (`L:/d:M:L`) | `/d:L:M` | I1, I2, I3 |
| mise のディレクトリが二つ (`M:/a:M2`) | `L:M:/a:M2` | I1, I2, I3 |
| `MISE_DATA_DIR=/x` で、`/x/shims` がある (`/a:/x/shims`) | `/a:L:/x/shims` | I1, I2, I3 |
| ファイルを一度読む | 各配列に `_local_bin_first` が一つ | I4 |
| ファイルを二度読む | 各配列に `_local_bin_first` が一つ | I4 |
| `M:/a` で読む | 読んだ後の PATH は `L:M:/a` | I5 |

## 受けいれ条件

この ADR の A1、A2、A3 で、[ADR 0164](0164-local-bin-before-mise.md) の受けいれ条件を置き換える。

- A1: 新しく開いた対話シェルで、`which adr-guard` が `~/.local/bin/adr-guard` を返す。
- A2: A1 のシェルで別のディレクトリに `cd` した後も、`which adr-guard` が `~/.local/bin/adr-guard` を返す。
- A3: A1 のシェルで、`~/.local/bin` に無いツール (`node` など) は mise のもの (`~/.local/share/mise/` の下) が使われる。[ADR 0164](0164-local-bin-before-mise.md) の手順は `~/.local/share/mise/installs/node/` の下を見るが、新しいシェルでは shim (`~/.local/share/mise/shims/node`) が返るので、基準を `~/.local/share/mise/` の下に変える。
- A4: `.envrc` で PATH にディレクトリを足したディレクトリに `cd` すると、そのディレクトリは `~/.local/bin` より前にある。

## テスト設計

`zsh/tests/local-bin-first.test.zsh` の [ADR 0164](0164-local-bin-before-mise.md) のテストを、この ADR の不変条件の表の各行のテストに置き換える。
テストは、`HOME` を一時ディレクトリにした `zsh -c` の中で、`zsh/lib/local-bin-first.zsh` を読むか、PATH を表の入力にしてから `_local_bin_first` を動かす。
テストの名前は、表の「不変条件」の列のとおりに `ADR 0165 I1, I2, I3: <入力の説明>` の形で付ける。

受けいれ条件は、mise とホームの実際の中身に依るので、実装の後に「調べ方」と同じ手順の本物の対話シェルで確かめる。
`DOTFILES` を実装のブランチにし、`XA1`、`XA2`、`XA3` の行を見る。
A4 は、`.envrc` に `PATH_add /tmp/direnvtest` を書いて `direnv allow` した一時ディレクトリに `cd` し、PATH の先頭の三つを見る。

## トレードオフ

プロンプトの前と `cd` の後に、PATH を並べ替える処理が毎回動く。
処理は zsh の配列の操作だけで、外部のコマンドを起こさない。

`~/.local/bin` を PATH の先頭へ移す方法のほうが、関数は短い。
しかし、その方法では direnv が足したものが `~/.local/bin` の後ろに回り、[ADR 0164](0164-local-bin-before-mise.md) の「実装しないこと」の決定が崩れる。
プロジェクトの `.envrc` で足した道具が `~/.local/bin` の同じ名前のコマンドに隠れるので、mise の最初のディレクトリの直前に置く方法を選ぶ。

mise のディレクトリを `MISE_DATA_DIR` などから求めるので、mise がそのほかの場所 (`mise.toml` の `_.path` など) に置いたディレクトリは、mise のディレクトリとして扱わない。
それらのディレクトリが mise の最初のディレクトリより前にあれば、`~/.local/bin` より前に残る。

mise の設定 `activate_aggressive` を使う方法もある。
しかし、`true` は mise のディレクトリを前に保つ設定で、逆の向きである。

## 参考文献

- zsh のフック関数 (`precmd_functions`、`chpwd_functions`): https://zsh.sourceforge.io/Doc/Release/Functions.html#Hook-Functions
