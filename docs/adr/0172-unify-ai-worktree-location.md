# ADR 0172: 3 AI が作成する Git worktree の置き場所を .worktrees と /private/tmp に統一する

Status: proposed

## 文脈

現在の共通指示 (`.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md`) の「Git運用方針」には、`rebase` の禁止と `--no-ff` マージの決まりだけが書かれており、エージェントが Git worktree を作成する置き場所は定まっていない。
そのため、Claude Code、Codex、および Gemini CLI / Antigravity のセッションごとに、`/private/tmp/claude-clones/...`、`~/.codex/worktrees/...`、あるいはリポジトリ外の別ディレクトリなど異なる場所へ worktree が作られている。

置き場所を統一する際は、`tett23` 管理のリポジトリと外部リポジトリで後片付けの仕組みを揃える必要がある。
`tett23` 管理のリポジトリでは `workspace-cleanup` ([ADR 0149](0149-workspace-cleanup-skill.md)、[ADR 0154](0154-setup-workspace-cleanup.md)、[ADR 0162](0162-clean-up-merged-pr-worktrees.md)) や `git/ignore` による管理が効く一方、`tett23` 管理でない外部リポジトリは `ghq get` で取得した後に worktree を切った場合でも `workspace-cleanup` の走査対象外になり、作業後に残りやすい。

そこで、3 AI（Claude Code、Codex、Gemini CLI / Antigravity）が作成する worktree の既定の置き場所を、`tett23` 管理のリポジトリでは `<リポジトリルート>/.worktrees/<名前>`、`tett23` 管理でない外部リポジトリでは `ghq get` で取得した上で `/private/tmp/` 配下に統一する。

## 調査した事項

- 三つの共通指示 (`.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md`) の「Git運用方針」は、`main`/`master` への `rebase` 禁止と `--no-ff` マージだけを定めており、worktree の作成先に関する記述は無い。同ファイルの「外部のリポジトリを調査するとき」は、`ghq list -p` で既存の clone を探し、無ければ `ghq get <リポジトリの URL>` で取得する旨を定めている。
- `git/config:114–115` は `[ghq] root = ~/repositories/src` を設定している。
- `git/ignore:52` には `.worktrees` がすでに記載されている。
- `bin/workspace-cleanup` (`flake.nix:193–201`) は `$HOME/repositories/src/github.com/tett23` 配下と `$HOME/.codex/worktrees` 配下の worktree を走査し、`adr_worktree` (`bin/workspace-cleanup:70–86`) でパスまたはブランチ名に `adr` や `proposal` を含む worktree を自動削除から保護する。リポジトリ配下の `.worktrees/proposals` 等であれば、`bin/workspace-cleanup` の走査と保護の対象にそのまま入る。
- `bin/tmp-cleanup` (`flake.nix:215–234`、[ADR 0155](0155-tmp-cleanup.md)) は `/private/tmp` のうち 3 日以上更新されていない自分所有の項目を毎日 4 時 45 分に削除する。
- `agents/skills/adr/SKILL.md:16` は「なければ、リポジトリと実行環境の worktree の決まりに従って一つ作る」と記しており、具体的なパスは共通指示やリポジトリ側の決まりに委ねている。

## 実装すること

1. `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「Git運用方針」に、次の二文を三つのファイルで一字一句一致させて追記する。

   `エージェントが tett23 管理のリポジトリで Git worktree を作成するときは、リポジトリのルート直下の .worktrees/<名前> に置く（実行環境の組み込み機能やリポジトリ固有の決まりが別の場所を指定する場合を除く）。`
   `tett23 管理でない外部リポジトリの worktree を作るときは、ghq get で取得した上で /private/tmp/ 配下に置く。`

2. `docs/specifications.md` の共通指示に関する記述へ、worktree の既定の置き場所を `.worktrees/<名前>` と外部リポジトリ向けの `/private/tmp/` に統一した旨と本 ADR へのリンクを追記する。

## 実装しないこと

- 既存の worktree（`/private/tmp/claude-clones/`、`~/.codex/worktrees/` 等）の強制移動や削除は行わない。
- `flake.nix` の `launchd.agents.workspace-cleanup` の `--worktree-root` 引数（`${homeDirectory}/.codex/worktrees`）および `bin/orch` の `.orch/worktrees/` は変更しない。
- ホスト側ランタイムが管理する隔離ワークスペース（Antigravity の `Workspace: "branch"` 等）の内部パスは変更しない。

## 不変条件

なし。
共通指示の運用規則だけを定める ADR であり、プログラムの入力に対して成り立つ性質を書けないためである。

## 受けいれ条件

- A1: `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「Git運用方針」に「実装すること」の 1 の二文が一致して含まれている。
- A2: `.worktrees/<名前>` 配下が `git/ignore` の `.worktrees` で無視され、`git status` で未追跡ファイルとして出ない。
- A3: `docs/specifications.md` に本 ADR へのリンクがある。

## テスト設計

- A1: `rg -n '^エージェントが tett23 管理のリポジトリで Git worktree を作成するときは' .claude/CLAUDE.md codex/AGENTS.md gemini/GEMINI.md` を実行し、3 ファイルの行が完全に一致することを確かめる。
- A2: `git check-ignore .worktrees/test` が `.worktrees/test` を返すことを確かめる。
- A3: `~/.local/bin/adr-guard links`、`check-status`、`check-numbers`、および `prh --rules ~/dotfiles/prh/prh.yml` を実行して通ることを確かめる。

## トレードオフ

`tett23` 管理のリポジトリでは `<リポジトリルート>/.worktrees/<名前>` に統一し、外部リポジトリでは `ghq get` の後に `/private/tmp/` 配下へ worktree を切ることで、自管理リポジトリは既存の `git/ignore` と `workspace-cleanup` で、外部リポジトリの一時作業は `tmp-cleanup` ([ADR 0155](0155-tmp-cleanup.md)) でそれぞれ扱える。

一方で、リポジトリ直下に `.worktrees/` が増えるため、`.gitignore` を無視する設定の検索ツールでは重複走査が起きうる。
また、外部リポジトリの `/private/tmp/` 配下の worktree を消した後に元リポジトリへ残る管理情報は、必要に応じて `git worktree prune` で整理する。

## 参考文献

- [ADR 0149](0149-workspace-cleanup-skill.md): 使い終わった worktree と Rust の target を片付ける workspace-cleanup スキルを足す
- [ADR 0154](0154-setup-workspace-cleanup.md): セットアップ時に workspace-cleanup を導入し、定期実行の設定を冪等にする
- [ADR 0155](0155-tmp-cleanup.md): /private/tmp を定期的に掃除する tmp-cleanup を足し、セットアップに含める
- [ADR 0162](0162-clean-up-merged-pr-worktrees.md): workspace-cleanup がマージ済み PR を照合し、ADR 用 worktree を保持する
