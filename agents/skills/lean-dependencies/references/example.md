# 出力例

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
