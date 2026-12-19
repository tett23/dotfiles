---
name: adr
description: ADR (docs/adr/) の決まり。採択の記録、修正と破棄、adr-guard の入れ方、ファイルの置き場所と名前、テンプレート、不変条件の書き方、精読、未実装の ADR の実装。ADR を書く・直す・採択する・実装する・破棄するとき、リポジトリに adr-guard を入れるとき、未実装の ADR をまとめて実装するときに使う。これらの前に必ず読む。
---

# ADR（docs/adr/）

リポジトリを初期化するときは、adr-guard の導入とあわせて、`docs-ci` スキルに従って CI を設定する。

ADR の作成と実装は、指示者の指定がなければサブエージェントで行う（起動できない環境では理由を示して親エージェントが進める）。
ADR に書く事実は、根拠のコマンドと出力が返ったものだけにする。

## 提案中の ADR の worktree

提案中の ADR は、リポジトリごとに一つの `adr-proposals` worktree（`tett23` 管理のリポジトリでは `.worktrees/adr-proposals`）にまとめる。
新しい ADR を書く前に `git worktree list` で既存の `adr-proposals` worktree（または旧名の提案用 worktree）を探し、あれば再利用する。なければ `.worktrees/adr-proposals` を一つ作る（実行環境やリポジトリ固有の決まりが別の場所を指定する場合はそちらに従う）。
モノレポでは、ルートと各モジュールの提案を同じ `adr-proposals` worktree に置く。
`adr-proposals` worktree は、PR のマージ後や片付けの際も削除しない。

同じ worktree に複数の提案があっても、採択時はレビューを終えた対象だけをコミットする。レビュー待ちの下書きはその worktree に残す。
指示者やメンテナーの確認や手作業が要るときは、`human-device` スキルに従う。
提案中の ADR の確認には `adr-guard proposed`（基準ディレクトリ配下を横断するときは `--recursive [--dir <ディレクトリ>] [--depth <N>]`）を使う。
採択済みの ADR の実装は[実装の手順](references/implementation.md)に従う。

## 用途ごとの手順

- ADR を書くか直す前に、[起案と精読](references/writing.md)を読む。
- 採択、ステータスの変更、破棄、後続の ADR による修正の記録には、[採択と状態の遷移](references/status.md)を読む。CI やベンチマークで確かめる受けいれ条件が残る ADR を `accepted` にするときも読む。
- リポジトリに adr-guard を入れるときは、[adr-guard の導入](references/setup.md)を読む。
- 採択済みの ADR を実装するときは、[実装の手順](references/implementation.md)と対象の ADR を読む。

ADR 作成後とドキュメント更新後は `adr-guard links --fix`、`adr-guard check-status`、および `adr-guard check-numbers` を実行して検査する（番号が重複したときは `adr-guard renumber --dry-run` で計画を確認してから `renumber` で修正する）。
コミット済み ADR の未リンク参照、相対パスリンク切れ、または GitHub コミットハッシュを一括で点検・修正するときは `adr-guard fix [--dry-run] [--adr-links] [--broken-links] [--commits]` を使う。
エージェントが構造化出力や各サブコマンドの仕様を確認するときは、各サブコマンドの `--ai` オプションおよび `adr-guard help <subcommand> --ai` を使う。
