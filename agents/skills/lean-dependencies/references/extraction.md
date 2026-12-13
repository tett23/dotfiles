# Lean の依存関係を取り出す

## 対象を決める

指示者が指定した宣言、ファイル、モジュールを調べる。
範囲の指定がなければ、対象リポジトリ内のすべての Lean のプロジェクトと、その名前付き宣言を対象にする。
ライブラリの宣言は、依存関係の説明に要る範囲で載せる。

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
