# ADR 0179: TLC を Nix で入れる

Status: proposed

## 文脈

指示者から、依存一覧に TLC を足すよう頼まれた。
TLC は、並行処理などの仕様を書く言語 TLA+ のモデル検査器である。

[ADR 0161](0161-tla-plus-model-checking-skill.md) で作った `tla-plus` スキルは TLC を使う。
しかし、TLC を入れる方法は決まっていない。
スキルにあるのは、JAR のパスを環境変数 `TLA2TOOLS_JAR` で渡す手順だけである。
今の手元では `command -v tlc` が何も返さない。

## 調査した事項

2026-12-30 に、`flake.lock` の nixpkgs (`d5cc6833999746cffdfe0598f7bc801a57b887a9`) と上流のリリースを調べた。

### nixpkgs のパッケージ

- `tlaplus` は 1.7.4 で、`pcal`、`tlasany`、`tlatex`、`tlc` のコマンドを持つ。`tlc -h` が示す TLC の版は「Version 2.19 of 08 August 2024」である。
- `tlc` は、Nix の `zulu-ca-jdk-8.0.492` (arm64 のバイナリ) の `java` を絶対パスで呼ぶ。mise の Java は使わない。
- `tlaplus` とこの JDK の合計は、ダウンロードが 95.1 MiB、展開後が 204.7 MiB である。
- `tlaplus18` は 1.8.0 である。
- `tlaplus-toolbox` (IDE の TLA+ Toolbox) は、aarch64-darwin で `meta.available` が false である。

### 上流の 1.8.0

上流の v1.8.0 は、GitHub で `prerelease` が false、公開日時が 2026-12-27T01:50:02Z である。
その `tla2tools.jar` は 2026-12-27T01:47:43Z に更新されている。
しかし、nixpkgs の `tlaplus18` が固定するハッシュは、この JAR のハッシュと一致しない。
そのため、`tlaplus18` が指すのは、今の正式版とは別の中身である。

| 対象 | SHA-256 (16 進) |
| --- | --- |
| 上流の今の `tla2tools.jar` | `660e7b331afbf57249801377f8352d12d953c838bf94e1dedd6b4c42bc6766c8` |
| `tlaplus18` が固定する値 (`sha256-OXgpd1xuyvhveunlybBi/N6jnxtp/J8Kmp8PYX3eSZ4=`) | `397829775c6ecaf86f7ae9e5c9b062fcdea39f1b69fc9f0a9a9f0f617dde499e` |

### 動作

二つの実行主体が二つのロックを取るモデル (「テスト設計」に示す) を、Nix の `tlc` で検査した。

- 取得順が同じなら、5 distinct states で探索を完了し、終了コードは 0 だった。
- 取得順が逆なら、「Deadlock reached」と 3 状態の反例を示し、終了コードは 11 だった。

一方、Claude Code のサンドボックスの中では、`tlc` は検査を終えられなかった。

- そのまま動かすと、Java の既定の一時ディレクトリ (`/var/folders/` の下) に書けない。標準モジュール `Naturals` を読めず、終了コードは 150 だった。
- `JAVA_TOOL_OPTIONS=-Djava.io.tmpdir=$TMPDIR` を付けると、RMI のポートの bind が「Operation not permitted」で失敗し、終了コードは 255 だった。

## 実装すること

依存の一覧と Nix の設定に TLC を足す。

- `dependencies.md` の「Install CLIs」に `tlc` を足し、nixpkgs の `tlaplus` を入れると注記する。
- `flake.nix` の `home.packages` に `pkgs.tlaplus` を足す。
- `.claude/skills/sync-deps/SKILL.md` の「名前マッピング」に、`tlc` → `pkgs.tlaplus` を足す。
- `docs/specifications.md` の「依存の管理」で、Z3 と elan の並びに、TLC は nixpkgs の `tlaplus` を入れると一行足す。

`agents/skills/tla-plus/SKILL.md` の「実行して結果を記録する」も変える。

- 既定の実行手順を、モデルのディレクトリで動かす次のコマンドに変える。

  ```sh
  tlc -workers 1 -config Model.cfg Model.tla
  ```

- `TLA2TOOLS_JAR` で JAR を渡す手順は、リポジトリが TLC の版を固定しているときのために残す。
- `tlc` は Claude Code のサンドボックスの中では動かないので、サンドボックスの外で動かすと書く。

適用 (`sudo darwin-rebuild switch`) はメンテナーが行う。

## 実装しないこと

- TLA+ Toolbox は入れない。
- nvim で TLA+ を書くための設定は足さない。
- 1.8.0 (`tlaplus18`) は採用しない。nixpkgs の `tlaplus` が上がれば、`bin/update-nix` で追従する。

## 不変条件

なし。依存の項目とスキルの手順だけを決めるため。

## 受けいれ条件

- A1: `nix build --no-link .#darwinConfigurations.dione.system` が成功する。
- A2: 適用の後、`command -v tlc` が Nix で入れた `tlc` のパスを返す。
- A3: 適用の後、サンドボックスの外で「テスト設計」のモデルを検査すると、取得順が同じなら終了コード 0 で、5 distinct states の探索を完了する。逆なら終了コード 11 で、「Deadlock reached」と 3 状態の反例を示す。
- A4: `dependencies.md`、`flake.nix`、`sync-deps` の名前マッピング、`tla-plus` スキル、`docs/specifications.md` が「実装すること」のとおりである。

## テスト設計

依存の追加と文書の変更なので、CI の自動テストは足さず、手で確かめる。

- A1: 適用の前に、書いてあるコマンドを実行する。
- A2: 適用の後に `command -v tlc` を実行する。パスは `/etc/profiles/per-user/` か `/nix/store/` の下になる。
- A3: 次の `Lock.tla` と二つの設定ファイルを同じディレクトリに置き、`tlc -workers 1 -config same.cfg Lock.tla` と `tlc -workers 1 -config reversed.cfg Lock.tla` を実行する。
- A4: 差分を「実装すること」と照らす。

`Lock.tla` の定数 `Same` は、二つの実行主体がロックを取る順が同じかを表す。

```tla
---- MODULE Lock ----
EXTENDS Naturals, Sequences
CONSTANT Same
VARIABLES pc, owner
vars == <<pc, owner>>
P == {1, 2}
Order(p) == IF Same \/ p = 1 THEN <<"a", "b">> ELSE <<"b", "a">>
Init == pc = [p \in P |-> 0] /\ owner = [l \in {"a", "b"} |-> 0]
Take(p) == /\ pc[p] < 2
           /\ owner[Order(p)[pc[p] + 1]] = 0
           /\ owner' = [owner EXCEPT ![Order(p)[pc[p] + 1]] = p]
           /\ pc' = [pc EXCEPT ![p] = @ + 1]
Release(p) == /\ pc[p] = 2
              /\ owner' = [l \in {"a", "b"} |-> IF owner[l] = p THEN 0 ELSE owner[l]]
              /\ pc' = [pc EXCEPT ![p] = 0]
Next == \E p \in P : Take(p) \/ Release(p)
Spec == Init /\ [][Next]_vars
Mutex == ~(pc[1] = 2 /\ pc[2] = 2)
====
```

`same.cfg` は次のとおりである。`reversed.cfg` は、`Same = TRUE` を `Same = FALSE` に変えたものである。

```
SPECIFICATION Spec
CONSTANT Same = TRUE
INVARIANT Mutex
```

## トレードオフ

- 版は nixpkgs に合わせるので、上流の正式版 1.8.0 より遅れる。
- mise の Java とは別に、TLC のための JDK 8 が入る。
- エージェントが TLC を動かすたびに、サンドボックスの外で動かす許可が要ることがある。

## 参考文献

- TLA+ のリリース: https://github.com/tlaplus/tlaplus/releases/tag/v1.8.0
- [TLC の公式ガイド](https://docs.tlapl.us/using:tlc:start)
- nixpkgs の `tlaplus`、`tlaplus18`、`tlaplus-toolbox` (`flake.lock` の版)
