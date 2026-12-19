# ADR 0178: 提案中の ADR をまとめる worktree の名前を adr-proposals に固定し、削除しない

Status: proposed

## 文脈

現在の `adr` スキル (`agents/skills/adr/SKILL.md:13–19`) は、提案中の ADR をリポジトリごとに一つの提案用 worktree にまとめると定めているが、その worktree の名前までは固定しておらず、削除しない旨も明記していない。
そのため、リポジトリやセッションごとに `.worktrees/proposals`、`/private/tmp/claude-clones/<repo>-<topic>`、`~/.codex/worktrees/adr-proposals/<repo>` のように名前と場所がばらつき、再利用や棚卸しのたびに対象を探し直す手間が生じている。

[ADR 0172](0172-unify-ai-worktree-location.md) により、`tett23` 管理のリポジトリで作成する worktree の親ディレクトリは `.worktrees/<名前>` に統一された。
2026-12-20 に、指示者は、提案中の ADR を `adr-proposals` worktree にまとめる旨を `adr` スキルに追記し、さらに `adr-proposals` は削除しない旨を定める ADR を作成するよう求めた。

そこで、`adr` スキルと `workspace-cleanup` スキルに提案用 worktree の標準名を `adr-proposals`（`tett23` 管理のリポジトリでは `.worktrees/adr-proposals`）と固定し、マージ後や片付けの際も削除しない規則を明記する。

## 調査した事項

- `agents/skills/adr/SKILL.md:13–19` は、`git worktree list` で既存の提案用 worktree を探して再利用し、無ければリポジトリと実行環境の決まりに従って一つ作ると記しているが、`adr-proposals` の名前と削除しない規則は記載していない。
- `agents/skills/workspace-cleanup/SKILL.md:13` と `:25–28` は、自動実行で ADR 用や提案用の worktree を保持する旨を書いているが、手動で対象を指定して片付ける手順には `adr-proposals` を削除しない旨が書かれていない。
- `git worktree list` の結果には、dotfiles だけでも `/Users/tett23/.codex/worktrees/adr-proposals/dotfiles`、`/Users/tett23/dotfiles/.worktrees/proposals`、および削除済みの `/private/tmp/claude-clones/dotfiles-*` が混在している。
- `bin/workspace-cleanup:70–86` の `adr_worktree` は、相対パスまたはブランチ名に `(^|[/_.-])(adr[0-9]*|adrs|proposal|proposals)($|[/_.-])` を含む worktree を自動削除から保護する。`.worktrees/adr-proposals` はこの条件にそのまま一致する。
- 三つの共通指示 (`.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md`) の「スキル」表の `adr` 行 (47 行) は、「提案はリポジトリごとに一つの worktree にまとめ」と記している。
- `docs/specifications.md:287–293` は `adr` スキルの決まりを要約し、295–296 行は `workspace-cleanup` による保護を記している。

## 実装すること

1. `agents/skills/adr/SKILL.md:13–19` の「## 提案中の ADR の worktree」を次のように更新する。
   - 提案中の ADR は、リポジトリごとに一つの `adr-proposals` worktree（`tett23` 管理のリポジトリでは [ADR 0172](0172-unify-ai-worktree-location.md) に従い `<リポジトリルート>/.worktrees/adr-proposals`）にまとめる旨を明記する。
   - 新しい ADR を書く前に `git worktree list` で既存の `adr-proposals` worktree（または旧名の提案用 worktree）を探し、あれば再利用する。無ければ `.worktrees/adr-proposals` を一つ作る（実行環境やリポジトリ固有の決まりが別の場所を指定する場合はそちらに従う）。
   - `adr-proposals` worktree は、PR のマージ後や片付けの際も削除しない旨を明記する。
2. `agents/skills/workspace-cleanup/SKILL.md:25–28` の手動削除手順に、`adr-proposals` worktree は削除しない旨を追記する。
3. 三つの共通指示 (`.claude/CLAUDE.md:47`、`codex/AGENTS.md:47`、`gemini/GEMINI.md:47`) の「スキル」表の `adr` 行にある「提案はリポジトリごとに一つの worktree にまとめ」を、「提案はリポジトリごとに一つの `adr-proposals` worktree にまとめ（削除しない）」に揃える。
4. `docs/specifications.md:287–293` と 295–296 行に、提案中の ADR を `adr-proposals` worktree（`tett23` 管理のリポジトリでは `.worktrees/adr-proposals`）にまとめて削除しない旨と本 ADR へのリンクを追記する。

## 実装しないこと

- 既存の別名の worktree（`.worktrees/proposals` や `~/.codex/worktrees/adr-proposals/dotfiles` 等）の自動移動や削除は行わない。
- `bin/workspace-cleanup` の保護判定ロジックは変更しない（`adr-proposals` は既に保護条件に一致する）。
- 外部リポジトリ（`tett23` 管理でないもの）の worktree 配置原則（`ghq get` 後に `/private/tmp/` 配下、[ADR 0172](0172-unify-ai-worktree-location.md)）は変更しない。

## 不変条件

なし。
提案用 worktree の命名と保持の規則をスキル文書と共通指示に明記する ADR であり、プログラムの入力に対して成り立つ性質を書けないためである。

## 受けいれ条件

- A1: `agents/skills/adr/SKILL.md` の「## 提案中の ADR の worktree」に、`adr-proposals` worktree（`tett23` 管理のリポジトリでは `.worktrees/adr-proposals`）へまとめる旨、既存検索および新規作成の手順、ならびに削除しない旨が書かれている。
- A2: `agents/skills/workspace-cleanup/SKILL.md` の手動削除手順に `adr-proposals` を削除しない旨が書かれている。
- A3: `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「スキル」表の `adr` 行が 3 ファイル一致で `adr-proposals` と「削除しない」を含む。
- A4: `docs/specifications.md` に `adr-proposals` を削除しない旨と本 ADR へのリンクがある。

## テスト設計

- A1、A2: `agents/skills/adr/SKILL.md`（13–24 行）と `agents/skills/workspace-cleanup/SKILL.md`（23–30 行）を読み、`adr-proposals`、`.worktrees/adr-proposals`、および削除しない旨の記載を確かめる。
- A3: `rg -n '^\| \`adr\`' .claude/CLAUDE.md codex/AGENTS.md gemini/GEMINI.md` の 3 行が完全に一致し、`adr-proposals` と「削除しない」を含むことを確かめる。
- A4: `~/.local/bin/adr-guard links`、`check-status`、`check-numbers`、および `prh --rules ~/dotfiles/prh/prh.yml` を実行して通ることを確かめる。

## トレードオフ

提案用 worktree の名前を `adr-proposals` に固定して削除しない規則にすることで、複数の AI やセッションから常に同じ場所を再利用でき、下書きやレビュー待ち ADR を誤って消すリスクを防げる。

一方で、既に `.worktrees/proposals` のような別名の提案用 worktree があるリポジトリでは、移行が完了するまで旧名の worktree と併存しうる。
また、継続的に残る worktree が増える点は、リポジトリごとに一つだけ持つ上限と、中身のブランチを都度 `master` / `main` へ追従させる運用で抑える。

## 参考文献

- [ADR 0162](0162-clean-up-merged-pr-worktrees.md): workspace-cleanup がマージ済み PR を照合し、ADR 用 worktree を保持する
- [ADR 0172](0172-unify-ai-worktree-location.md): 3 AI が作成する Git worktree の置き場所を .worktrees と /private/tmp に統一する
