---
name: lean-dependencies
description: Lean 4 の証明を新しく書くときに、公理、定理、定義と依存関係を設計して指示者のレビューを受ける。既存の公理と定理の依存関係や `sorry` と `admit` の位置と感染を調べるときにも使う。公理を上にした縦の Mermaid 図を含む Markdown を docs/ の直下に置き、Lean のコードを変える PR ごとに更新する。
---

# Lean の公理と定理の依存関係

Lean 4 の証明を新しく書くときは、先に「証明の設計をレビューに出す」に従う。
既存のコードを調べるときは、「対象を決める」から進め、実際の公理と定理の依存関係や `sorry` の感染をまとめる (dotfiles の docs/adr/0147、docs/adr/0148)。
リポジトリに固有の手順 (生成するモジュールの作り方、記録の読み方) は、そのリポジトリの文書とスクリプトから読み取る。

## 証明の設計をレビューに出す

1. 示すべき結論から、公理、補題、結論の定理と、それらの命題に必要な定義を決める。公理は、最終的な証明で前提として採用する仮定に限る。Lean に宣言と定義を書き、新しく書く補題と定理の証明を `by sorry` で仮置きする。「ビルドする」に従って、命題と定義を Lean が受理することを確かめる。
2. 「文書の置き場所と更新」に従って、レビュー用の Markdown を書く。図は「図の描き方」に従い、公理から補題を経て結論の定理に至る予定の依存関係を描く。裸の `by sorry` からは証明で使う予定の依存先を取り出せないため、設計に基づいて辺を描き、予定の依存関係だと図の前に書く。公理の命題と採用理由、各定理と補題の命題と役割、命題を読むのに必要な定義の Lean コードと意味を添える。
3. Markdown を指示者に提示し、設計の承認を受けるまで証明に着手しない。指摘を受けたら、Lean の骨組みと Markdown を更新して、再度レビューに出す。
4. 承認後に `sorry` を証明に置き換える。公理、命題、定義、図に示した依存関係の設計を変える必要が出たら、Lean の骨組みと Markdown を更新し、設計の承認を受けてから証明を再開する。証明を書いた後は、ビルドして対象の定理の公理依存を調べ、新たに書いた証明に `sorryAx` への直接・間接の依存が残っていないことを確かめる。Markdown は実際の依存関係で更新する。

## 対象を決める

指示者が指定した宣言、ファイル、モジュールを調べる。
範囲の指定がなければ、対象リポジトリ内のすべての Lean のプロジェクトと、その名前付き宣言を対象にする。
ライブラリの宣言は、依存関係の説明に要る範囲で載せる。

## 文書の置き場所と更新

Lean のコードを追加、変更、削除する PR ごとに、実際の依存関係を調べて文書を更新し、Lean の変更と同じ PR に含める。
PR のレビュー中に Lean のコードを変えたときも、変更後のコードで確かめ直し、同じ PR の文書に反映する。

- 既定の保存先は、対象リポジトリの `docs/lean-dependencies.md` である。
- 指示者が範囲を絞ったときは、範囲ごとに `docs/lean-dependencies-<範囲の名前>.md` に書く。範囲の名前は、モジュール名やディレクトリ名を kebab-case にしたものとする。
- 調べるたびに新しいファイルを作らず、同じ文書を書き換える。前の結果は Git の履歴で追う。
- 文書の頭に、調べたコミット (`git rev-parse HEAD`)、Lean のバージョン (`lean --version`)、範囲、更新した日付を書く。
- 保存先に、このスキルの出力ではない文書 (頭に調べたコミットと範囲の行が無いもの) があるときは、書き換えずに指示者に確かめる。
- 定理が多く、文書が数 MB になるときは、範囲を絞った文書に分けることを指示者に勧める。

## ビルドする

プロジェクトの形に合わせて、次のどれかでビルドする。
プロジェクトが指定する Lean のバージョンとビルド手順を使う。

- **lakefile のあるプロジェクト**: `lake build` でビルドし、下の取り出しは `lake env lean <ファイル>` で動かす。
- **lakefile の無いプロジェクト**: リポジトリの検査のスクリプト (`check.sh` など) を読み、同じ方法でビルドする。スクリプトが無いときは、次の手順でビルドする。
  1. 各ファイルの `import` の行から、モジュールの依存の順序を決める。モジュールの名前がファイル名と重ならないことを確かめる。
  2. 順序に従って、`LEAN_PATH=<一時ディレクトリ> lean -o <一時ディレクトリ>/<モジュール>.olean <ファイル>` でコンパイルする。依存しあわないモジュールは並列に動かしてよい。
  3. `lean -o` は、入力のファイルが作業ディレクトリの下にないと止まる。作業ディレクトリの外のファイル (生成したファイルなど) は、そのファイルのディレクトリで動かす。
- **生成するモジュールがあるとき**: リポジトリの生成の手順 (README、スクリプト、CI の設定) で作る。作れないときは、そのモジュールと、それに依存するモジュールを「未確認」とする。

コンパイルに失敗したモジュールは、文書の「未確認の範囲」に書く。

## 宣言と依存を取り出す

ビルドしたモジュールごとに、次の Lean のコードを一時ファイルに書いて動かす。
`Example` は対象のモジュールの名前に置き換える。
Lean 4.7.0 で動くことを確かめてある。

```lean
import Lean
import Example
open Lean Elab Command

partial def userDeps (env : Environment) (seen : IO.Ref NameSet) (c : Name) : CommandElabM (Array Name) := do
  let some info := env.find? c | return #[]
  let mut acc := #[]
  for d in info.type.getUsedConstants ++ ((info.value?.map Expr.getUsedConstants).getD #[]) do
    if (← seen.get).contains d then continue
    seen.modify (·.insert d)
    match env.find? d with
    | some (.thmInfo _) =>
      if (← findDeclarationRanges? d).isSome then acc := acc.push d
      else acc := acc ++ (← userDeps env seen d)
    | some (.axiomInfo _) => acc := acc.push d
    | _ => pure ()
  return acc

run_cmd do
  let env ← getEnv
  let some idx := env.getModuleIdx? `Example | throwError "no module"
  for (name, info) in env.constants.map₁.toList do
    unless env.getModuleIdxFor? name == some idx do continue
    let some range ← findDeclarationRanges? name | continue
    let line := range.range.pos.line
    match info with
    | .axiomInfo _ =>
      let ty ← liftTermElabM (Meta.ppExpr info.type)
      IO.println (toJson (Json.mkObj [("kind", "axiom"), ("name", toString name), ("line", line), ("type", toString ty)])).compress
    | .thmInfo _ =>
      let seen ← IO.mkRef ({} : NameSet)
      let deps ← userDeps env seen name
      let (_, st) := ((CollectAxioms.collect name).run env).run {}
      let ty ← liftTermElabM (Meta.ppExpr info.type)
      IO.println (toJson (Json.mkObj [("kind", "theorem"), ("name", toString name), ("line", line),
        ("deps", toJson (deps.map toString)), ("axioms", toJson (st.axioms.map toString)), ("type", toString ty)])).compress
    | _ => pure ()
```

このコードは、一つの定理や公理を一行の JSON で出す。

- `deps`: 定理の型と証明項に現れる定理と公理。Lean が作った宣言の位置を持たない補助の定理は、中をたどって、位置を持つ定理につなぐ。これをたどらないと、定理間の辺が欠ける。
- `axioms`: `#print axioms` と同じ `Lean.CollectAxioms.collect` で集めた公理。定義や補助定理を経由して使う公理も含む。
- 宣言の位置を持たない定理と公理 (Lean が作ったもの) は出さない。

Lean のバージョンによって API の名前が違うことがある (Lean 4.7.0 には `ConstantInfo.getUsedConstants` が無い)。
動かないときは、そのバージョンの Lean のソースで名前を確かめて直す。
private の宣言は、名前が `_private` で始まる形で出る。

## `sorry` の位置と感染を確かめる

- `axioms` に `sorryAx` がある定理を、**`sorry` に感染した定理**とする。
- 感染した定理を、次の二つに分ける。
  - **直接**: 自分の証明 (または型) に `sorry` か `admit` を含む定理。
  - **経由**: 自分には含まないが、感染した定理や定義を使うために感染した定理。どの宣言を経由したかを書く。
- ソースの中の位置は、`rg -n '\b(sorry|admit|sorryAx)\b' -- <対象のディレクトリ>` で候補を拾い、注釈、文字列、識別子と、証明や定義で使う箇所を読み分ける。位置ごとに、ファイル、行、宣言の名前を書く。

## 定理を結論と補題に分ける

範囲の中の定理を、次の二つに分ける。

- **結論の定理**: 範囲の中のどの定理からも使われない定理。そのモジュールが示したいことである。
- **補題**: 範囲の中のほかの定理の証明に使われる定理。

結論の定理には、概要と、なぜ必要かを文章で書く。
補題は、名前、命題、使われる先、行を表にする。
補題の「使われる先」が、その補題がなぜ必要かを表す。
公理は、一つずつ概要となぜ必要かを書く。

## 概要となぜ必要か

### 概要の出どころ

概要は、次の順に探す。

1. リポジトリの文書 (調査の記録、ADR、仕様書) の、その定理についての記述
2. 定理の名前が指す ADR の番号 (不変条件や受けいれ条件。`adr0352_i5` のような名前)
3. 定理の直前の docstring と注釈
4. 命題と、そこに使われる定義のソース

1 と 2 で取った概要は、その文書の言葉のまま使う。
3 と 4 で書いた概要には、使った出どころ (注釈、命題、定義のソース) を添える。
どれでも確かめられないときは、推測で埋めずに「未確認」と書き、Lean の命題を添える。

3 と 4 で書く概要が多いときは、サブエージェントに、モジュールごとに分けて任せてよい。
任せるときは、定理の名前、命題、直前の注釈、関係する文書のパスを JSON で渡す。
返させるのは、一文の概要と、使った出どころだけにする。
返った件数が渡した件数と合うことを確かめ、いくつかを抜き出して命題と照らす。

### なぜ必要か

- 公理は、証明せずに仮定する理由と、その公理が表すもの (外の仕様、Lean で証明できない性質、後で証明する予定の穴など) を書く。Lean の標準の公理 (`propext`、`Quot.sound`、`Classical.choice`) は、どの機能から入るかを書く。
- 結論の定理は、どの ADR の不変条件や、どの文書の主張を示すかを書く。確かめられないときは「このモジュールが示す結論である」とだけ書く。
- 補題は、使われる先の定理を書く。

### モジュールの目的

モジュールごとに、そのモジュールが何を示すためのものかを書く。
リポジトリの文書 (調査の記録、ADR、仕様書、README) と、ファイルの頭の注釈から取る。
取れないときは「未確認」と書く。

## 文書の形

文書には、次の節をこの順に置く。

1. 頭の情報 (調べたコミット、Lean のバージョン、範囲、更新した日付)
2. 公理の一覧 (概要、なぜ必要か、由来、依存する定理の数)
3. モジュールの依存図
4. モジュールごとの節 (目的、結論の定理、補題、定理の図)
5. `sorry` の位置と感染
6. 未確認の範囲 (ビルドできなかったモジュール、目的を確かめられなかったモジュール)

該当が無い項目と、未確認の項目は、それぞれそう書く。

### 図の描き方

- 図は `mermaid` のコードブロックに、`flowchart TB` (縦) で描く。
- 矢印は、依存先から使う側へ向ける。公理から出た矢印が下へ流れる。
- 公理は `subgraph axioms["公理"]` にまとめ、図の先頭に書く。公理がいちばん上の段に並ぶ。
- 公理依存は点線 `-.->`、定理間の直接の参照は実線 `-->` で描き、凡例を図の前に書く。
- 公理の点線は、公理を最初に持ち込む定理 (依存先がその公理を持たない定理) にだけ引く。そこから実線をたどった定理も、同じ公理に依存する。
- `sorry` に感染した定理は、`classDef sorry` で色を変え、ノードの名前の後に「(sorry)」を付ける。表にも同じ「(sorry)」を付ける。
- **モジュールの依存図**: 定理を持つモジュールを一枚に描く。あるモジュールの定理が別のモジュールの定理を使うとき、実線を引く。感染した定理を含むモジュールに「(sorry)」を付ける。
- **定理の図**: 定理が 40 個までのモジュールは、すべての定理を描く。それより多いモジュールは、結論の定理と公理だけを描く。

## 組み立てる

取り出した JSON から文書を組み立てる作業は、使い捨てのスクリプトで行ってよい。
スクリプトは作業用の一時ディレクトリに置き、対象のリポジトリには置かない。
文書を書いた後に、見出しの数 (`#### 結論の定理` などがモジュールの数だけあるか) と、「未確認」の数を数えて報告する。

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

このとき、文書の公理の一覧、モジュールの節、`sorry` の節は次のようになる。
モジュールが一つなので、モジュールの依存図は省く。

### 公理の一覧

| 公理 | 概要 | なぜ必要か | 由来 | 依存する定理の数 |
| --- | --- | --- | --- | --- |
| `Demo.assumed` | 命題 `True` の証明を仮定する。 | 例のために、明示した公理への依存を作る。 | `Example.lean:2` | 1 |
| `sorryAx` | 任意の型の項を仮定する。 | Lean が `sorry` と `admit` の elaboration に使う。証明の穴を表す。 | Lean の組み込み | 2 |

### `Example`

- ファイル: `Example.lean`
- 定理: 4 個 (結論 3 個、補題 1 個)

目的: 公理への依存と、`sorry` の感染の例を示す。

#### 結論の定理

| 定理 | 概要 | なぜ必要か | 行 |
| --- | --- | --- | --- |
| `Demo.fromAxiom` | `Demo.assumed` を使って `True` を示す。 | 公理に依存する定理の例である。 | 3 |
| `Demo.downstream` (sorry) | `Demo.unfinished` の左側を取り出して `True` を示す。 | 感染が経由で広がる例である。 | 8 |
| `Demo.clean` | `True` を示す。 | 公理に依存しない定理の例である。 | 9 |

#### 補題

| 補題 | 命題 | 使われる先 | 行 |
| --- | --- | --- | --- |
| `Demo.unfinished` (sorry) | `True ∧ True` | `Demo.downstream` | 4 |

#### 定理の図

点線は公理依存、実線は定理間の直接の参照である。
「(sorry)」の付いた定理は、`sorry` に感染している。

```mermaid
flowchart TB
  subgraph axioms["公理"]
    assumed["Demo.assumed"]
    sorryAx["sorryAx"]
  end
  fromAxiom["fromAxiom"]
  unfinished["unfinished (sorry)"]
  downstream["downstream (sorry)"]
  clean["clean"]
  assumed -.-> fromAxiom
  sorryAx -.-> unfinished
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
