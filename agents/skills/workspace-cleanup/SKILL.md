---
name: workspace-cleanup
description: 使い終わった Git worktree や Rust の target を片付ける。削除候補の確認、指定した対象の削除、macOS の定期実行の確認を頼まれたときに使う。
---

# Worktree と Rust のビルド成果物の片付け

## 自動実行の確認

macOS のユーザー LaunchAgent `com.tett23.workspace-cleanup` が毎日 4 時 30 分に `bin/workspace-cleanup --apply` を実行する。対象は `~/repositories/src/github.com/tett23` 直下のリポジトリと、そこに登録されていて同じ範囲内か `~/.codex/worktrees` 配下にある worktree。この定期処理は Claude Code と Codex が使うローカルのファイルに対して動く。

- `launchctl print "gui/$(id -u)/com.tett23.workspace-cleanup"` で、ジョブの登録、起動回数、直近の終了ステータスを確かめる。結果は `~/Library/Logs/workspace-cleanup.log` を読む。
- Worktree は、リモート追跡ブランチに統合済みで、最後の Git 操作から 3 日以上経過したものが候補になる。認証済みの `gh` があれば、候補の判定に必要なリポジトリで既定ブランチの参照を取得し、マージ済み PR も照合する。ADR 用または提案用とパスやブランチ名で分かる worktree と、プロセスが使っている worktree は保持する。
- Rust は、checkout 直下の Git で無視された Cargo のキャッシュで、3 日間更新されていない `target` が候補になる。プロセスが使っている checkout は保持される。

定期実行と同じ範囲をプレビューするには、次のコマンドを使う。`--apply` を最初の引数に渡すと、対象の参照を取得し、確認した候補を削除する。プレビューでは手元の参照を使う。古い `target` を削除して初めて条件を満たす worktree は、実行時の候補となる。

```sh
"${DOTFILES:-$HOME/dotfiles}/bin/workspace-cleanup" \
  --worktree-root "$HOME/.codex/worktrees" "$HOME/repositories/src/github.com/tett23"
```

## 対象を指定して片付ける

明示的に指定された範囲で片付けるときは、パスと削除内容を先に確かめる。
指示者やメンテナーの確認や手作業が要るときは、`human-device` スキルに従う。

- Worktree は `worktree-cleaner --root "$repo_scope"` で候補を調べ、許可されたパスを `--remove "$worktree_path"` で個別に削除する。GitHub で squash merge したブランチも調べるときは `--remote-base --github-merged` を一覧と削除の両方に加える。`--github-merged` は認証済みの `gh` で GitHub に問い合わせる。`adr-proposals` worktree は削除しない。
- Rust は、ビルド時と同じ作業ディレクトリと設定で Cargo の出力先を確かめる。ビルドやテストが終了し、出力先を共有していないことを確かめた上で `cargo clean --dry-run --verbose` を実行する。許可されたパッケージやプロファイルのオプションを指定し、削除範囲を確かめた後で `--dry-run` を外す。
