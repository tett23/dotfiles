---
name: adr
description: ADR (docs/adr/) の決まり。採択の記録、修正と破棄、adr-guard の入れ方、ファイルの置き場所と名前、テンプレート、不変条件の書き方、精読、未実装の ADR の実装。ADR を書く・直す・採択する・実装する・破棄するとき、リポジトリに adr-guard を入れるとき、未実装の ADR をまとめて実装するときに使う。これらの前に必ず読む。
---

# ADR（docs/adr/）

リポジトリを初期化するときは、adr-guard の導入とあわせて、`docs-ci` スキルに従って CI を設定する。

ADR は、サブエージェントに書かせず、既定のモデルで書く。
調べものはサブエージェントに任せてよいが、ADR に書く事実は、根拠のコマンドと出力が返ったものだけにする。

## 提案中の ADR の worktree

提案中の ADR は、リポジトリごとに一つの提案用 worktree にまとめる。
新しい ADR を書く前に `git worktree list` で既存の提案用 worktree を探し、あれば再利用する。なければ、リポジトリと実行環境の worktree の決まりに従って一つ作る。
モノレポでは、ルートと各モジュールの提案を同じ worktree に置く。

同じ worktree に複数の提案があっても、採択時はレビューを終えた対象だけをコミットする。レビュー待ちの下書きはその worktree に残す。
採択済みの ADR の実装は[実装の手順](references/implementation.md)に従う。

## 用途ごとの手順

- ADR を書くか直す前に、[起案と精読](references/writing.md)を読む。
- 採択、ステータスの変更、破棄、後続の ADR による修正の記録には、[採択と状態の遷移](references/status.md)を読む。CI やベンチマークで確かめる受けいれ条件が残る ADR を `accepted` にするときも読む。
- リポジトリに adr-guard を入れるときは、[adr-guard の導入](references/setup.md)を読む。
- 採択済みの ADR を実装するときは、[実装の手順](references/implementation.md)と対象の ADR を読む。

ADR作成後とドキュメント更新後は `adr-guard links --fix` でADRのリンクをチェックし、修正する。
