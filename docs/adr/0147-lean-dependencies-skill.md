# ADR 0147: Lean 4 の公理と定理の依存関係を調べるスキルを置く

Status: superseded [{"part":"実装すること (公理と定理の一つずつに概要となぜ必要かを書くこと)","by":["docs/adr/0148-lean-dependencies-at-scale.md"]},{"part":"実装すること (図の向きと sorry の印: 図の分け方)","by":["docs/adr/0148-lean-dependencies-at-scale.md"]}]

## 文脈

golem などのリポジトリは、Lean 4 で証明を書いている。
証明の確かさを判断するには、各定理がどの公理に依存するか、どの定理を使うか、`sorry` で穴の空いた証明に依存していないかを知る必要がある。
今は、この調べものを頼むたびに手順を指示している。
そのため、調べ方と文書の形が、頼むたびに変わる。

2026-12-02 に、指示者は、この調べものを `lean-dependencies` スキルにするよう求めた。
求めた形は次のとおりである。

- 依存図は縦に描き、公理をいちばん上に置く。
- `sorry` に依存する (感染している) 定理に、印を付ける。
- 結果は一つの文書にまとめ、調べるたびに同じ文書を更新する。
- 公理と定理ごとに、概要と、なぜ必要かを文章で書く。

## 調査した事項

- golem の `docs/lean-dependencies.md` (コミットしていない) は、スキルの使い方と、報告の例を書いた下書きである。例の依存図は `flowchart LR` (横) で描いている。
- dotfiles の `agents/skills/lean-dependencies/SKILL.md` (コミットしていない) は、調べる手順の下書きである。次のことを書いている。
  - 宣言の種類を Lean の環境で確かめる。
  - 公理依存は `#print axioms` で確かめる。
  - 定理間の直接依存は、型と elaboration 後の証明項に現れる定数で確かめる。
  - `sorry` と `admit` の候補を `rg` で拾い、読み分ける。
  - 既定の保存先は `docs/lean-dependencies.md` とする。
- `.claude/CLAUDE.md` と `codex/AGENTS.md` のスキルの表には、`lean-dependencies` の行を足してある (コミットしていない)。
- `~/.claude/skills/lean-dependencies` と `~/.agents/skills/lean-dependencies` は、`agents/skills/lean-dependencies` への手で作ったシンボリックリンクである。`flake.nix` には、このスキルの行が無い (`flake.nix:66`〜`:81` に、ほかのスキルの行がある)。
- golem の `docs/research/` には、ADR 0351 の対象ごとの依存関係の記録が 127 ある (`*-proof-dependencies.md`)。図はどれも `flowchart LR` である。
- dotfiles の決まりは、調査のまとめを `docs/research/` に置くと定める ([ADR 0129](0129-standard-docs-layout.md))。
- 指示者は、このスキルの出力を `docs/` の直下に置くよう求めた (2026-12-02)。

## 実装すること

1. `agents/skills/lean-dependencies/SKILL.md` を、下書きをもとに次の形で置く。
   - 調べ方は、下書きの手順 (Lean の環境での宣言の確かめ、`#print axioms`、証明項の定数、`sorry` と `admit` の読み分け) を引き継ぐ。
   - **文書の置き場所と更新**: 既定の保存先を `docs/lean-dependencies.md` とする。指示者が範囲を絞ったときは、範囲ごとに `docs/lean-dependencies-<範囲の名前>.md` とする。保存先に、このスキルの出力ではない文書 (頭に調べたコミットと範囲の行が無いもの) があるときは、書き換えずに指示者に確かめる。調べるたびに、新しいファイルを作らず、同じ文書を書き換える。文書の頭に、調べたコミット、Lean のバージョン、範囲、更新した日付を書く。
   - **概要となぜ必要か**: 公理と定理ごとに、概要 (前提と結論) と、なぜ必要か (公理なら、証明せずに仮定する理由と、それが表すもの。定理なら、どの定理の証明に使われるか、何を示すための部品か) を文章で書く。理由をソース、注釈、ADR、仕様書で確かめられないときは、「未確認」と書く。
   - **図の向き**: 依存図は `flowchart TB` で描く。矢印は依存先から使う側へ向ける。公理は `subgraph` にまとめて図の先頭に置き、いちばん上の段に並べる。
   - **`sorry` の印**: `#print axioms` に `sorryAx` が現れる定理を、`sorry` に感染した定理とする。図では `classDef` で色を変え、名前の後に「(sorry)」を付ける。一覧の表にも同じ印を付ける。`sorry` や `admit` を直接含む定理と、ほかの定理を経由して感染した定理を、文書の中で分けて書く。
   - golem の下書きの報告の例を、上の形 (縦の図、公理が上、印) に直して、スキルの例として載せる。
2. `flake.nix` に、`~/.claude/skills/lean-dependencies` と `~/.agents/skills/lean-dependencies` の行を足す。
3. `.claude/CLAUDE.md` と `codex/AGENTS.md` のスキルの表の `lean-dependencies` の行を、上の形に合わせて直す。
4. [ADR 0129](0129-standard-docs-layout.md) に、このスキルの出力を `docs/research/` ではなく `docs/` の直下に置く例外を、補足として記録する (`superseded` の `kind` を `supplement` にする)。
5. 仕様書の、管理するスキルの一覧 (`docs/specifications.md:84`) とスキルの段落に、このスキルを書く。

## 実装しないこと

- golem の `docs/research/` にある 127 の記録は、変えない。golem の ADR で決めた記録であり、形を変えるのは golem の側で決めるためである。
- golem の下書き (`docs/lean-dependencies.md`) は、dotfiles では消さない。既定の保存先と同じパスなので、golem で初めてスキルを動かす前に、指示者に確かめて消すか移す。
- 依存関係を取り出すツールは作らない。Lean の環境で `run_cmd` と `#print axioms` を動かす手順で足りるためである。
- 定理の数が多いときの図の分け方は、下書きのとおり、モジュールや定理群ごとに分けることだけを決める。

## 不変条件

なし。
スキルの手順と文書の形を決める ADR であり、入力に対して成り立つ性質を書けないためである。

## 受けいれ条件

- A1: `agents/skills/lean-dependencies/SKILL.md` が、実装すること 1 の各項 (置き場所と更新、概要となぜ必要か、図の向き、`sorry` の印) を持つ。
- A2: `flake.nix` を評価した結果に、`~/.claude/skills/lean-dependencies` と `~/.agents/skills/lean-dependencies` がある。
- A3: スキルの例の Mermaid の図が、`flowchart TB` で、公理の `subgraph` が先頭にあり、`sorry` に感染した定理に印がある。
- A4: golem でスキルを一度動かし、`docs/lean-dependencies.md` ができること、二度目に動かしたときに同じ文書が更新されることを確かめる。

## テスト設計

- A1、A3: `grep` で、各項の見出しと、例の `flowchart TB`、`subgraph`、`classDef`、「(sorry)」を数える。文書の決まりなので、自動のテストは書かない。
- A2: `nix eval` で home-manager の `home.file` の名前の一覧を出し、二つのパスがあることを確かめる。
- A4: 手で確かめる。確かめるまで、ロードマップの「手で確かめる項目」に載せる。

## トレードオフ

- 出力を `docs/` の直下に置くので、`docs/research/` に置く決まり ([ADR 0129](0129-standard-docs-layout.md)) の例外になる。調べるたびに書き換える、今の状態の文書であり、調べた時点の記録とは性格が違うためである。
- 一つの文書を書き換えるので、前の結果は Git の履歴でしか追えない。代わりに、今の依存関係を一か所で読める。
- 「なぜ必要か」をソースから確かめられない定理が多いと、「未確認」が並ぶ。推測で埋めないことを選んだ。
- 縦の図は、定理が多いと縦に長くなる。公理を上に置く読みやすさを選び、大きい図は分ける。

## 参考文献

- Lean 4 の `#print axioms`: Lean のソース `src/Lean/Elab/Print.lean`
- Mermaid の flowchart: https://mermaid.js.org/syntax/flowchart.html
