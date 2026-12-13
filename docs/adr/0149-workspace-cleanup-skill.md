# ADR 0149: Worktree と Rust のビルド成果物を定期的に片付ける

Status: superseded [{"part":"実装すること (LaunchAgent の登録方法と worktree-cleaner の導入)","by":["docs/adr/0154-setup-workspace-cleanup.md"]},{"part":"実装すること (worktree の統合判定と保護条件)","by":["docs/adr/0162-clean-up-merged-pr-worktrees.md"]},{"part":"実装しないこと (リモート参照の更新と GitHub への問い合わせ)","by":["docs/adr/0162-clean-up-merged-pr-worktrees.md"]},{"part":"トレードオフ (squash merge の手動片付け)","by":["docs/adr/0162-clean-up-merged-pr-worktrees.md"]}]

## 文脈

作業や検証を終えた linked worktree と、Rust のビルドで使った `target` がローカルに残る。片付けるためには、Git の変更が失われないことと、別の作業が対象を使用中でないことを確かめる必要がある。指示者は、定期実行かフックからこの片付けを行えるスキルを求めた。

## 調査した事項

- 手元の `worktree-cleaner --help` には、候補の一覧、`--remove PATH`、既定で 24 時間の Git 操作の保護期間がある。確認した checkout の README では、既定で未マージ、ロック付き、変更のある worktree と、ignored ファイルを含む worktree を保持する。保護期間の判定に用いるのは Git の管理ファイルの更新時刻である。
- 手元の Cargo 1.100.0 の `cargo clean --help` には `--dry-run`、`--profile`、`--doc` がある。Cargo Book では、ビルド成果物の出力先と中間ファイルの出力先は別に設定できる。

## 実装すること

macOS のユーザー LaunchAgent が、ログイン中に毎日 4 時 30 分に `bin/workspace-cleanup` を実行する。対象は `~/repositories/src/github.com/tett23` の直下にある Git リポジトリと、そのリポジトリに登録されていて同じ範囲内か `~/.codex/worktrees` 配下にある worktree とする。定期処理は Claude Code と Codex が使うローカルのファイルに対して動く。

Rust の片付けでは、checkout の直下に `Cargo.toml` と Cargo のキャッシュタグ付きの `target` があることを確かめる。配下に最近 3 日間に更新されたファイルやディレクトリがなければ、Git が無視している `target` を `git clean -fdX` で片付ける。Git の管理ファイルを含むディレクトリ、追跡中か無視されていないファイルを含むディレクトリ、シンボリックリンク、現在使われている checkout は対象から外す。

worktree の片付けでは、`worktree-cleaner` で最後に取得したリモート追跡ブランチに統合済みの候補を調べ、Git の操作から 3 日（72 時間）以上経過した候補を個別に削除する。統合済みの detached HEAD も含める。稼働中のプロセスが使っているパスは保持する。Git の管理状態は `worktree-cleaner` が削除直前に再判定する。

スキルと共通指示に、削除の条件、プレビュー、LaunchAgent の確認方法を書く。スクリプトは既定で候補を表示し、実行引数 `--apply` がある場合に削除する。定期実行用の LaunchAgent は `--apply` を渡す。

## 実装しないこと

別の場所へ設定した Cargo の出力先と、共有キャッシュの自動削除は範囲外とする。リモート参照の更新、GitHub への問い合わせ、ロックの解除、未マージの worktree や任意の ignored ファイルの削除は範囲外とする。

## 不変条件

- I1: プレビューで削除コマンドを実行する件数は 0 件である。
- I2: Rust の片付けは対象 checkout の直下にある、Git が無視している 3 日以上更新されていない Cargo の `target` に限る。
- I3: worktree の削除では、個別のパスと 72 時間の保護期間を `worktree-cleaner` に渡して削除時の再判定を受ける。
- I4: プロセスが使用している checkout は保持する。

| 入力 | 期待 | 不変条件 |
| --- | --- | --- |
| プレビューで古い Cargo キャッシュが 1 件 | 候補を表示しファイルを保持する | I1 |
| 最終更新から 3 日以上経過した Cargo キャッシュ | ほかの条件も満たせば片付ける | I2 |
| 新しい Cargo キャッシュ、タグなし、または追跡中のファイルを含む `target` | 保持する | I2 |
| 最後の Git 操作から 72 時間未満の worktree | 保持する | I3 |
| 削除直前にロックされた worktree | `worktree-cleaner` が保持する | I3 |
| プロセスの作業ディレクトリが checkout の中にある | 保持する | I4 |

## 受けいれ条件

- A1: 一時環境で、削除可能な worktree と古い Cargo キャッシュをプレビューしてから片付けられる。
- A2: ユーザー LaunchAgent を登録し、毎日の実行時刻と引数を確認できる。
- A3: Home Manager の評価結果に Claude Code と Codex のスキルへのリンクがある。

## テスト設計

- A1、I1、I2、I3、I4 は一時リポジトリで確認する。最終更新から 3 日が経過する前後の Cargo キャッシュと、最後の Git 操作から 3 日が経過する前後の統合済み worktree を用意する。未マージとロック付きの worktree、作業ディレクトリを置いたプロセスも用意する。
- A2 は `plutil -lint` と `launchctl print` で確認する。
- A3 は `nix eval` で Home Manager のリンクを確認する。

## トレードオフ

保護期間が過ぎたキャッシュを削除した後は、成果物が必要になったときにビルドし直す。既定ブランチのリモート追跡参照に含まれない squash merge の worktree は、手動で統合を確認して片付ける。

## 参考文献

- [worktree-cleaner の README](https://github.com/tett23/worktree-cleaner#usage)
- [Cargo Book の `cargo clean`](https://doc.rust-lang.org/cargo/commands/cargo-clean.html)
- [Cargo Book の Build Cache](https://doc.rust-lang.org/cargo/reference/build-cache.html)
- [Apple の launchd 定期実行の説明](https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/ScheduledJobs.html)
