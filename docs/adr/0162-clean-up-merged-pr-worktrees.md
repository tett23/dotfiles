# ADR 0162: マージ済み PR の worktree を定期的に片付ける

Status: accepted-pending

## 文脈

PR がマージされた後は、対応する追加 worktree を自動で片付ける。
提案のレビューや ADR の実装に使う worktree は、PR の状態にかかわらず保持する。

## 調査した事項

[ADR 0149](0149-workspace-cleanup-skill.md) と [ADR 0154](0154-setup-workspace-cleanup.md) に基づき、毎日 4 時 30 分に `bin/workspace-cleanup --apply` が動く。
現行の処理は、手元のリモート追跡ブランチを基準に統合済みかどうかを判定する。
`worktree-cleaner` は `--remote-base --github-merged` を指定すると、GitHub のマージ済み PR の先端が worktree の HEAD と一致し、マージコミットが基準ブランチに含まれる場合を統合済みと扱う。

## 実装すること

既存の定期処理で、片付け候補になり得る追加 worktree がある GitHub のリポジトリのうち、手元で未統合と判定したものについて、その既定ブランチのリモート追跡参照を更新する。
続いて `worktree-cleaner` の GitHub 照合を使い、通常のマージ、squash merge、rebase merge を認識する。
GitHub の照合には認証済みの `gh` を使う。

worktree のパスまたはブランチ名が ADR 用や提案用であることを示す場合は、自動削除から除外する。
従来の経過時間、ロック、変更ファイル、プロセスの使用状況の検査を維持する。
この変更は、[ADR 0149](0149-workspace-cleanup-skill.md) の統合判定と保護条件、リモート参照の更新と GitHub への照会の扱い、squash merge の確認方法を更新する。

## 不変条件

- I1: ADR 用と提案用の worktree は、どの検査で統合済みと判定されても自動削除の対象にしない。
- I2: GitHub の照合や取得に失敗したときは、手元の基準で統合を確認できる作業ツリーだけを削除候補にする。

| 入力 | 期待 | 不変条件 |
| --- | --- | --- |
| マージ済みで、ブランチ名が `implement/adr-0162` | 保持 | I1 |
| `adr-proposals` 配下で、ブランチ名が一般の作業用 | 保持 | I1 |
| 基準に含まれず、PR の取得に失敗 | 保持 | I2 |

## 受けいれ条件

- A1: PR の先端と一致する clean な追加 worktree で既存の保護条件を全て満たせば、定期処理の削除候補になる。
- A2: ADR 用の worktree は保持される。プレビューでは削除とリモート追跡参照の更新を行わない。

## テスト設計

- I1、A2: 一般の統合済み、ADR 用ブランチ、ADR 用のディレクトリにある追加 worktree を一時リポジトリに作り、候補を比較する。
- I2、A1: 一時リポジトリと GitHub 応答のテスト用データで、取得後に判定できるマージ済み PR と、照合できない PR を区別する。
- A2: シェル構文と差分を検査し、登録済み LaunchAgent の引数と実行時刻を照合する。

## トレードオフ

候補になり得る未統合のブランチがあるときは、日次処理で GitHub に問い合わせる。
最後の Git 操作から 3 日が経過してから候補にするため、マージから削除までには時間差がある。

## 参考文献

- [ADR 0149](0149-workspace-cleanup-skill.md)
- [ADR 0154](0154-setup-workspace-cleanup.md)
- [worktree-cleaner の仕様](https://github.com/tett23/worktree-cleaner/blob/main/docs/specifications.md)
