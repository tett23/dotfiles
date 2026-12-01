---
name: lean-dependencies
description: Lean 4 の公理と定理の一覧、概要となぜ必要か、依存関係、`sorry` と `admit` の位置と感染を調べ、縦の Mermaid 図を含む Markdown を docs/ の直下にまとめ、調べるたびに同じ文書を更新する。定理の前提や未完了の証明を確認したいときに使う。
---

# Lean の公理と定理の依存関係

このスキルは、Lean 4 を使うリポジトリで、定理がどの公理と定理に依存し、どの定理が `sorry` に感染しているかを調べ、一つの文書にまとめる (dotfiles の docs/adr/0147)。

## 対象を決める

指示者が指定した宣言、ファイル、モジュールを調べる。
範囲の指定がなければ、対象リポジトリ内のすべての Lean プロジェクトと、その名前付き宣言を対象にする。
ライブラリの宣言は、依存関係の説明に要る範囲で載せる。
プロジェクトごとに、そのプロジェクトが指定する Lean のバージョンとビルド手順を使う。

## 文書の置き場所と更新

- 既定の保存先は、対象リポジトリの `docs/lean-dependencies.md` である。
- 指示者が範囲を絞ったときは、範囲ごとに `docs/lean-dependencies-<範囲の名前>.md` に書く。範囲の名前は、モジュール名やディレクトリ名を kebab-case にしたものとする。
- 調べるたびに新しいファイルを作らず、同じ文書を書き換える。前の結果は Git の履歴で追う。
- 文書の頭に、調べたコミット (`git rev-parse HEAD`)、Lean のバージョン (`lean --version`)、範囲、更新した日付を書く。
- 保存先に、このスキルの出力ではない文書 (頭に調べたコミットと範囲の行が無いもの) があるときは、書き換えずに指示者に確かめる。

## 宣言と依存を確かめる

- 公理と定理は、Lean の環境にある宣言の種類とソースを照らして確かめる。名前付きの private 宣言も調べる。Lean が生成した宣言を載せるときは、その由来を書く。
- 公理依存は、対象の各定理について `#print axioms` で確かめる。この結果には、定理の型や証明が、定義や補助定理を経由して使う公理も含まれる。対象の中で宣言された公理は、使われていなくても一覧に載せる。依存先として現れた公理は、宣言元と命題を確かめる。
- 定理間の直接依存は、型と elaboration 後の証明項に現れる定数を、環境で定理に解決して確かめる。補助定理や定義を経由する関係も図に載せるときは、経由する宣言を確かめ、直接の参照と区別する。証明スクリプトの中の識別子は、調べる手がかりにだけ使う。

たとえば `Example` をビルドしてから、同じプロジェクトの環境で、一時ファイルに次のコマンドを書いて動かす。
`import Example` と `modules` は、対象に合わせる。

```lean
import Lean
import Example

open Lean Elab Command

run_cmd do
  let env ← getEnv
  let modules := [`Example]
  for (name, info) in env.constants.toList do
    let some index := env.getModuleIdxFor? name | continue
    let moduleName := env.allImportedModuleNames[index.toNat]!
    unless modules.contains moduleName do continue
    match info with
    | .axiomInfo _ =>
      logInfo m!"AXIOM {moduleName} {name}"
    | .thmInfo theoremInfo =>
      let names := info.type.getUsedConstants ++ theoremInfo.value.getUsedConstants
      let range ← findDeclarationRanges? name
      let line := (range.map (·.selectionRange.pos.line)).getD 0
      logInfo m!"THEOREM {moduleName} {name} {line} {(toJson (names.toList.map Name.toString)).compress}"
      if range.isSome then
        elabCommand (← `(#print axioms $(mkIdent name)))
    | _ => pure ()
```

この例は、定理ごとの定数の参照を並べる。
図に載せる定理の名前と照らし、重なる辺を一つにまとめる。
宣言の位置が得られない定理の公理依存は、別に確かめる。
Lean のバージョンやモジュールの公開範囲によっては、インポート先から定理の本体や private 宣言を調べられないことがある。
そのときは、定義元の一時コピーで宣言を elaboration した環境を調べる。
ビルドに失敗した範囲や、取り出せなかった証明項は、「未確認」と書く。

## `sorry` の位置と感染を確かめる

- 対象のソースを Lean で確かめ、`sorry` の診断が出た宣言を調べる。
- 診断が宣言の名前を指すときは、ソースの中の各 `sorry` と `admit` の位置を別に確かめる。`rg -n '\b(sorry|admit|sorryAx)\b' -- <対象のディレクトリ>` で候補を拾い、注釈、文字列、識別子と、証明や定義で使う箇所を読み分ける。`sorryAx` を直接呼ぶ箇所があれば、そのことを書く。
- `#print axioms` に `sorryAx` が現れる定理を、**`sorry` に感染した定理**とする。
- 感染した定理を、次の二つに分ける。
  - **直接**: 自分の証明 (または型) に `sorry` か `admit` を含む定理。
  - **経由**: 自分には含まないが、感染した定理や定義を使うために感染した定理。どの宣言を経由したかを書く。
- 位置ごとに、ファイル、行、分かれば列、宣言の名前を書く。診断や公理依存しか確かめられないときは、特定できた位置の粒度を書く。

## 概要となぜ必要か

公理と定理ごとに、次の二つを文章で書く。
表のセルに収まらないときは、一覧の後に宣言ごとの小見出しを立てて書く。

- **概要**: 何を主張するか。主な前提と結論が分かるように書く。完全修飾名と、ソースの位置を添える。
- **なぜ必要か**:
  - 公理は、証明せずに仮定する理由と、その公理が表すもの (外の仕様、Lean で証明できない性質、後で証明する予定の穴など) を書く。
  - 定理は、どの定理の証明に使われるか、何を示すための部品かを書く。どこからも使われない定理は、それ自体が示したい結論か、使われていない部品かを書く。
- 理由は、ソースの注釈、docstring、ADR、仕様書、ロードマップで確かめる。確かめられないときは、推測で埋めずに「未確認」と書く。

## 文書の形

文書には、次の節をこの順に置く。

1. 頭の情報 (調べたコミット、Lean のバージョン、範囲、更新した日付)
2. 公理の一覧 (概要となぜ必要か)
3. 定理の一覧 (概要となぜ必要か、`sorry` の印)
4. 依存図
5. `sorry` の位置と感染
6. 未確認の範囲

該当が無い項目と、未確認の項目は、それぞれそう書く。

### 依存図の描き方

- 図は `mermaid` のコードブロックに、`flowchart TB` (縦) で描く。
- 矢印は、依存先から使う側へ向ける。公理から出た矢印が下の定理へ流れる。
- 公理は `subgraph axioms["公理"]` にまとめ、図の先頭に書く。公理がいちばん上の段に並ぶ。
- 公理と定理の依存 (推移的なもの) と、定理間の直接の依存を、一つの図に描いてよい。辺の種類を分けるときは、凡例を図の前に書く (たとえば、公理依存は点線 `-.->`、定理間の直接の参照は実線 `-->`)。
- `sorry` に感染した定理は、`classDef sorry` で色を変え、ノードの名前の後に「(sorry)」を付ける。一覧の表にも同じ「(sorry)」を付ける。
- `sorryAx` は、ほかの公理と同じく公理の `subgraph` に置く。
- 図が大きいときは、モジュールや定理群ごとに分け、それぞれの図が載せる範囲を書く。

## 例

次の `Example.lean` は、明示した公理に依存する定理と、証明の穴を含む定理の例である。

```lean
namespace Demo
axiom assumed : True
theorem fromAxiom : True := assumed
theorem unfinished : True ∧ True := by
  constructor
  · sorry
  · admit
theorem downstream : True := unfinished.1
theorem clean : True := trivial
end Demo
```

このとき、文書の公理の一覧、定理の一覧、依存図、`sorry` の節は次のようになる。

### 公理の一覧

| 公理 | 概要 | なぜ必要か | 由来 |
| --- | --- | --- | --- |
| `Demo.assumed` | 命題 `True` の証明を仮定する。 | 例のために、明示した公理への依存を作る。 | `Example.lean:2` |
| `sorryAx` | 任意の型の項を仮定する。 | Lean が `sorry` と `admit` の elaboration に使う。証明の穴を表す。 | Lean の組み込み |

### 定理の一覧

| 定理 | 概要 | なぜ必要か | 宣言の位置 |
| --- | --- | --- | --- |
| `Demo.fromAxiom` | `Demo.assumed` を使って `True` を示す。 | 公理に依存する定理の例。どこからも使われない。 | `Example.lean:3` |
| `Demo.unfinished` (sorry) | `True ∧ True` を主張する。 | `Demo.downstream` の証明の部品。 | `Example.lean:4` |
| `Demo.downstream` (sorry) | `Demo.unfinished` の左側を取り出して `True` を示す。 | 感染が経由で広がる例。どこからも使われない。 | `Example.lean:8` |
| `Demo.clean` | `True` を示す。 | 公理に依存しない定理の例。どこからも使われない。 | `Example.lean:9` |

### 依存図

点線は公理依存 (`#print axioms` の結果)、実線は定理間の直接の参照である。
「(sorry)」の付いた定理は、`sorry` に感染している。

```mermaid
flowchart TB
  subgraph axioms["公理"]
    assumed["Demo.assumed"]
    sorryAx["sorryAx"]
  end
  fromAxiom["Demo.fromAxiom"]
  unfinished["Demo.unfinished (sorry)"]
  downstream["Demo.downstream (sorry)"]
  clean["Demo.clean"]
  assumed -.-> fromAxiom
  sorryAx -.-> unfinished
  sorryAx -.-> downstream
  unfinished --> downstream
  classDef sorry fill:#fde2e2,stroke:#c0392b,color:#7b1d1d
  class unfinished,downstream sorry
```

### `sorry` の位置と感染

直接:

| 位置 | 宣言 | 使用箇所 |
| --- | --- | --- |
| `Example.lean:6` | `Demo.unfinished` | 左側の `True` の証明に `sorry` を使う。 |
| `Example.lean:7` | `Demo.unfinished` | 右側の `True` の証明に `admit` を使う。 |

経由:

| 定理 | 経由した宣言 |
| --- | --- |
| `Demo.downstream` | `Demo.unfinished` |
