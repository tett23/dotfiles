# dotfiles

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/tett23/dotfiles/HEAD/install.sh | sh
```

これだけで以下が完了します (冪等。失敗したら同じコマンドを再実行)。

1. Xcode Command Line Tools
2. `~/dotfiles` への clone (HTTPS)
3. `bootstrap.sh`: Nix → nix-darwin / home-manager / GUI アプリ / dotfiles のリンク (途中で sudo のパスワードを聞かれます)。Nix のインストーラーは、`bootstrap.sh` に書いた sha256 と一致するときだけ動かします。
4. `mise install`: 言語 / ツール
5. ghcup で Haskell の ghc・cabal
6. `worktree-cleaner`（未導入時のみ `~/.local/bin` に配置）
7. git の hook (コミット済みの ADR の変更を防ぐ adr-guard)

`DOTFILES` / `DOTFILES_REPO` / `DOTFILES_BRANCH` / `DOTFILES_REMOTE` 環境変数で clone 先などを上書きできます。
`DOTFILES_SKIP_HASKELL=1` で、ghcup での ghc・cabal のインストール (大きい) を省けます。

clone は SSH 鍵が無くてもできるよう HTTPS で行い、その後 `origin` を SSH の URL
(`git@github.com:tett23/dotfiles.git`) に切り替えます。手元で `git pull` / `push` するには SSH 鍵の設定が必要です
(`install.sh` の再実行は SSH 鍵が無くても動きます)。

### 手で clone した場合

コミット済みの ADR の変更を防ぐ git の hook (adr-guard。`mise install` で入る) を有効にします。

```sh
git config core.hooksPath .githooks
```

## テスト

テストはツールごとに置き場所が違います。CI (`.github/workflows/ci.yml`) では zsh のテストを実行します。

| 対象                            | 置き場所                         | 実行コマンド                                                              |
| ------------------------------- | -------------------------------- | ------------------------------------------------------------------------- |
| zsh                             | `zsh/tests/`                     | `for t in zsh/tests/*.test.zsh; do zsh $t \|\| echo "FAIL $t"; done` (1 つだけなら `zsh zsh/tests/<名前>.test.zsh`) |
| usage-hint (Claude Code の mod) | `.claude/mods/usage-hint/tests/` | `claude plugin test .claude/mods/usage-hint`                              |
| task-marks (Claude Code の mod) | `.claude/mods/task-marks/tests/` | `claude plugin test .claude/mods/task-marks`                              |

mod の型検査は、`.claude/mods/usage-hint` と `.claude/mods/task-marks` で `tsc --noEmit -p .` を実行します (`tsc` は mise で入れる TypeScript 7。
型定義は Claude Code が mod を読み込んだときに生成します)。

## ドキュメント

現在の仕様は [docs/specifications.md](docs/specifications.md)、依存の一覧は [dependencies.md](dependencies.md)、
設計判断は [docs/adr](docs/adr) を参照。

EPUB の適合性を確認する `epubcheck` は Nix で導入します。

リポジトリの CI を設定するときは [docs-ci スキル](agents/skills/docs-ci/SKILL.md) を参照します。
技術調査、監査、性能調査を書くときは [research スキル](agents/skills/research/SKILL.md) のテンプレートを使えます。

形式検証では Lean 4 を既定とします。競合やロックの取り合いを調べるときは、[tla-plus スキル](agents/skills/tla-plus/SKILL.md) に従って TLA+ と TLC を使います。

## エージェントに共通の指示とスキル

[Codex](codex/AGENTS.md)、[Claude Code](.claude/CLAUDE.md)、[Gemini CLI](gemini/GEMINI.md) の共通指示に、使うスキルと作業前に必要な要点を載せています。
[ADR](agents/skills/adr/SKILL.md) と [Lean の依存関係](agents/skills/lean-dependencies/SKILL.md) のスキルは、まず `SKILL.md` を読み、行う作業に対応する参照文書へ進みます。

採択済み ADR の一括実装は、実装待ちの候補を列挙するところから始めます。対象の確かめ方や作業の分担、テストログの確認は、[採択済み ADR の実装](agents/skills/adr/references/implementation.md) を参照してください。

## Worktree と Rust のビルド成果物の片付け

Claude Code、Codex、Gemini の [`workspace-cleanup` スキル](agents/skills/workspace-cleanup/SKILL.md) で、削除の条件と候補を確認できます。LaunchAgent (`com.tett23.workspace-cleanup`) の登録は `bootstrap.sh`（home-manager）で、`worktree-cleaner` の `~/.local/bin` への配置は `install.sh` で自動的に行われ、毎日 4 時 30 分に条件を満たした worktree と Rust の `target` を片付けます。実行結果は `~/Library/Logs/workspace-cleanup.log` に記録されます。

認証済みの `gh` があれば、定期処理はマージ済み PR も照合します。ADR 用と提案用の worktree は保持します。
