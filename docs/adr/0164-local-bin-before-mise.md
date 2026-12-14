# ADR 0164: 対話シェルの PATH で `~/.local/bin` を mise より前に置く

Status: superseded-pending [{"part":"調査した事項","by":["docs/adr/0165-keep-local-bin-first-with-hooks.md"]},{"part":"実装すること","by":["docs/adr/0165-keep-local-bin-first-with-hooks.md"]},{"part":"不変条件","by":["docs/adr/0165-keep-local-bin-first-with-hooks.md"]},{"part":"受けいれ条件","by":["docs/adr/0165-keep-local-bin-first-with-hooks.md"]}]

## 文脈

[ADR 0023](0023-fix-remaining-audit-items-2.md) は、`~/.local/bin` が PATH の先頭に入る問題への対処として、`~/.local/bin` を mise の後ろに下げた。
当時は、uv のインストーラが追記した `~/.local/bin/env` の読み込みで `~/.local/bin` が先頭に入り、公式インストーラ版の claude や uv のツールが mise より優先されていた。
[ADR 0023](0023-fix-remaining-audit-items-2.md) は、対話シェルの PATH の優先順位を「mise → `~/.local/bin`・`~/bin` → home-manager → Nix 本体 → システム」と決めた (Z6)。
同じ ADR は、公式インストーラ版の claude を削除し、Nix 版に一本化するとも決めた (N5)。

しかし、手元でビルドしたものや、リリースから直接取ってきたものを試すときは、mise が管理する版より `~/.local/bin` の版を使いたい。
今の並びでは、`~/.local/bin` に新しい版を置いても、mise が同じ名前のコマンドを持っていればそちらが使われる。
たとえば、adr-guard の v0.15.0 を `~/.local/bin` に置いても、`which adr-guard` は mise の 0.13.1 を返す。
mise の版は lock ファイル (`mise/mise.lock`) で固定されているので、それを更新するまでは mise の版が変わらない。

そのため、対話シェルの PATH では `~/.local/bin` を mise より前に置き、`~/.local/bin` に置いたものを最優先にする。

## 調査した事項

mise は、`mise activate` の後に PATH の先頭へ足したディレクトリを、自分のディレクトリで上書きしない。
これは、mise の設定 `activate_aggressive` が `false` (既定値) のときの振る舞いである。
mise の設定の文書 (2026-12-14 に取得) は、`activate_aggressive` を次のように説明している。

> Keep mise's tool directories ahead of `PATH` entries added after `mise activate`.

手元の設定は次のとおり `false` だった。

```console
$ mise settings get activate_aggressive
false
```

実際に、mise を有効にした対話シェルで `~/.local/bin` を先頭へ足し、mise のフック (`mise hook-env`) を動かした後も、`~/.local/bin` のコマンドが使われた。
変更後の `zsh/zshrc` で同じ結果になるかは、受けいれ条件の A1 と A2 で確かめる。

```console
$ zsh -i -c 'export PATH="$HOME/.local/bin:$PATH"; eval "$(mise hook-env -s zsh)"; which adr-guard peg-hs'
/Users/tett23/.local/bin/adr-guard
/Users/tett23/.local/bin/peg-hs
```

今の対話シェルでは、`zsh/exports.sh` が `~/.local/bin` を PATH に足し、その後に `zsh/zshrc` の `mise activate` が mise のディレクトリを先頭に入れる。
2026-12-14 の手元の PATH では、mise の adr-guard のディレクトリが 4 番目、`~/.local/bin` が 27 番目にあった。

```console
$ echo $PATH | tr ':' '\n' | rg -n 'local/bin$|adr-guard'
4:/Users/tett23/.local/share/mise/installs/github-tett23-adr-guard/0.13.1
27:/Users/tett23/.local/bin
```

`~/.local/bin` の実行できるコマンドのうち、今はほかの場所のものが使われているものは、次の 3 つだった。
各コマンドについて、`which -a` の最初の結果がそのコマンド自身でないものを数えた。

| コマンド | 今使われているもの | 変えた後に使われるもの |
| --- | --- | --- |
| `adr-guard` | mise の 0.13.1 | `~/.local/bin` の 0.15.0 |
| `peg-hs` | mise の `0.1.0-rc6` | `~/.local/bin` のもの (`peg-hs --version` は `peg-hs 0.1.0.0`) |
| `claude` | mise の shim (`~/.local/share/mise/shims/claude`) | 公式インストーラ版 (`~/.local/share/claude/versions/2.1.322` へのリンク) |

公式インストーラ版の claude は、[ADR 0023](0023-fix-remaining-audit-items-2.md) の N5 で削除した後に、再び `~/.local/bin/claude` に置かれていた。
いつ、何が置いたかは未確認である。

`~/.local/bin` の `env` と `env.fish` は、どちらも実行権限が無い (`-rw-r--r--`)。
zsh のコマンドの検索は実行権限の無いファイルを飛ばすので、`~/.local/bin` を先頭に置いても `env` は `/usr/bin/env` のままだった。

```console
$ zsh -i -c 'export PATH="$HOME/.local/bin:$PATH"; eval "$(mise hook-env -s zsh)"; whence -p env'
/usr/bin/env
```

direnv は、`~/.local/bin` を先頭に置いた後でも、`.envrc` で足したディレクトリを `~/.local/bin` より前に入れた。
`.envrc` に `export PATH=/tmp/direnvtest:$PATH` を書いたディレクトリで `direnv export zsh` を評価すると、PATH の先頭は `/tmp/direnvtest:/Users/tett23/.local/bin` だった。

## 実装すること

`zsh/zshrc` の `__cached_eval mise mise activate zsh` の次の行で、`zsh/lib/local-bin-first.zsh` を読み、`~/.local/bin` を PATH の先頭に移す。
PATH に `~/.local/bin` が既にあれば、その項目を除いてから先頭に置き、同じディレクトリを二度入れない。
処理を別のファイルに置くのは、テストからこのファイルだけを読めるようにするためである。

対話シェルの PATH の優先順位は「`~/.local/bin` → mise → `~/bin` → home-manager → Nix 本体 → システム」とする。
`~/bin` は mise の後ろに残るので、[ADR 0023](0023-fix-remaining-audit-items-2.md) で一組にしていた `~/.local/bin` と `~/bin` の並びは分かれる。

この変更は、[ADR 0023](0023-fix-remaining-audit-items-2.md) の次の二つを変える。

- Z6 で決めた優先順位のうち、`~/.local/bin` の位置。
- Consequences の節の「`~/.local/bin` のツールより mise の言語・ツールが優先される」。

`~/.local/bin/env` を読み込まない決まりは変えない。

上の表の 3 つのコマンドは、`~/.local/bin` のものに切り替わる。
`claude` が公式インストーラ版に切り替わることも受け入れる。
[ADR 0023](0023-fix-remaining-audit-items-2.md) の N5 は公式インストーラ版を削除すると決めたが、この ADR では `~/.local/bin/claude` を消さず、残っているものを使う。

PATH の優先順位を説明する次の注釈を、新しい順に直す。

- `zsh/exports.sh` の「PATH の優先順位」の注釈。
- `zsh/zshrc` の `mise activate` の前の「shims を最優先にする」の注釈。
- `zsh/zshrc` の末尾の「`~/.local/bin` を PATH の先頭に足し mise より優先させるので読み込まない」の注釈。

`docs/specifications.md` の PATH の優先順位の項目も直し、この ADR へのリンクを付ける。
README には PATH の優先順位の記述が無いので、直さない。

## 実装しないこと

- `~/bin` の位置は変えない。
- `~/.local/bin` の中身 (`env`、`env.fish`、`claude` など) は消さない、動かさない。
- mise の設定 (`activate_aggressive` など) と lock ファイルは変えない。
- 非対話のシェル (`zsh -c` など) の PATH は変えない。PATH は `zsh/exports.sh` と `zsh/zshrc` で設定し、`~/.zshenv` では変えない ([ADR 0055](0055-improvements-2026-10-13.md))。
- direnv がプロジェクトのディレクトリで PATH の先頭に足すものは、今までどおり `~/.local/bin` より前に入る。

## 不変条件

PATH の項目は文字列として比べる。
末尾にスラッシュの付いた `$HOME/.local/bin/` などの別の書き方は、`$HOME/.local/bin` と同じものとして扱わない。

- I1: `zsh/lib/local-bin-first.zsh` を読んだ後の PATH の最初の項目は、`$HOME/.local/bin` である。
- I2: `zsh/lib/local-bin-first.zsh` を読んだ後の PATH に、`$HOME/.local/bin` はちょうど一つだけある。
- I3: `zsh/lib/local-bin-first.zsh` を読んだ後の PATH から `$HOME/.local/bin` を除いた並びは、読む前の PATH から `$HOME/.local/bin` を除いた並びと同じである。

| 入力 (読む前の PATH) | 期待 (読んだ後の PATH) | 不変条件 |
| --- | --- | --- |
| 空 | `$HOME/.local/bin` | I1, I2, I3 |
| `$HOME/.local/bin` が無い (`/a:/b`) | `$HOME/.local/bin:/a:/b` | I1, I2, I3 |
| `$HOME/.local/bin` だけ | `$HOME/.local/bin` | I1, I2, I3 |
| `$HOME/.local/bin` が先頭に一つ (`$HOME/.local/bin:/a`) | `$HOME/.local/bin:/a` | I1, I2, I3 |
| `$HOME/.local/bin` が途中に一つ (`/mise:$HOME/.local/bin:/b`) | `$HOME/.local/bin:/mise:/b` | I1, I2, I3 |
| `$HOME/.local/bin` が二つ (`/a:$HOME/.local/bin:/b:$HOME/.local/bin`) | `$HOME/.local/bin:/a:/b` | I1, I2, I3 |

## 受けいれ条件

- A1: 新しく開いた対話シェルで、`which adr-guard` が `~/.local/bin/adr-guard` を返す。
- A2: A1 のシェルで別のディレクトリに `cd` して mise のフックが動いた後も、`which adr-guard` が `~/.local/bin/adr-guard` を返す。
- A3: A1 のシェルで、`~/.local/bin` に無いツール (`node` など) は mise のものが使われる。

## テスト設計

`zsh/tests/local-bin-first.test.zsh` を足す。
テストは、`HOME` を一時ディレクトリにし、`PATH` を不変条件の表の入力にしてから `zsh/lib/local-bin-first.zsh` を読み、読んだ後の PATH を確かめる。
テストの名前は `ADR 0164 I1, I2, I3: <入力の説明>` とする。
CI は `zsh/tests/*.test.zsh` をすべて動かすので ([ADR 0046](0046-fix-audit-non-breaking.md))、ワークフローは変えない。

受けいれ条件は、mise とホームの実際の中身に依るので、実装の後に手で確かめる。

- A1: 新しい対話シェルを開き、`which adr-guard` を動かす。
- A2: 同じシェルで `cd ~/dotfiles && cd -` の後に `which adr-guard` を動かす。
- A3: 同じシェルで `which node` を動かし、`~/.local/share/mise/installs/node/` の下を返すことを見る。

## トレードオフ

`~/.local/bin` を最優先にすると、`~/.local/bin` に古い版が残っていたときも、そちらが使われる。
mise で版を上げても、`~/.local/bin` に同じ名前のコマンドがあれば効かない。
今の `claude` と `peg-hs` がこの例で、mise の版から `~/.local/bin` の版に切り替わる。
`~/.local/bin` に置いたものは、使い終わったら消す必要がある。

コマンドごとに mise から外す方法もある。
しかし、その方法では、`~/.local/bin` で試すコマンドを変えるたびに mise の設定と lock ファイルを直すことになる。

## 参考文献

- mise の設定 `activate_aggressive` (2026-12-14 に取得): https://mise.jdx.dev/configuration/settings.html#activate_aggressive
