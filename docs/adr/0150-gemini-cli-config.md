# ADR 0150: Gemini CLI の設定を Claude Code と Codex に合わせて dotfiles で管理する

Status: superseded [{"part":"実装すること (サブエージェント名 auditor、reader、runner を tier1、tier2、tier3 に改める)","by":["docs/adr/0168-define-human-and-agent-tier-devices.md"]}]

## 文脈

Claude Code (`.claude/`) と Codex (`codex/`) の設定が dotfiles にあり、指示者からこれを真似て Gemini CLI の設定を追加するよう頼まれた。

## 調査した事項

Gemini CLI の公式ドキュメント (geminicli.com) で次の仕様を確認した。

- 全リポジトリ共通の指示は `~/.gemini/GEMINI.md` に置く。
- ユーザー設定は `~/.gemini/settings.json` に置く。
- スキルは `~/.gemini/skills/` に加えて `~/.agents/skills/` も自動で探索する。dotfiles では既に `agents/skills/` 配下のスキルを `~/.agents/skills/<名前>` にリンクしている ([ADR 0118](0118-split-instructions-into-skills.md))。
- カスタムサブエージェントは `~/.gemini/agents/*.md` に YAML frontmatter 付きの Markdown として定義する。`name`・`description`・`kind` (`local`)・`tools`・`model` を指定できる。
- フックは `settings.json` の `hooks` に設定する。`BeforeTool` と `AfterTool` があり、ファイル書き込み・編集ツール (`write_file`・`replace`) の引数 `tool_input` には `file_path` が渡る。終了コード 2 でブロックまたは結果の差し替え (標準エラー出力のモデルへの通知) を行う。
- `tools.truncateToolOutputThreshold` でツール出力の切り詰め文字数を設定できる (`.claude/settings.json` の `bashOutputMaxChars` に相当)。

## 実装すること

- `gemini/GEMINI.md` を作り、`.claude/CLAUDE.md` をもとに Gemini CLI 向け (出力の言語の主語、「モデルの使い分け」のモデルとエージェントの置き場所) に合わせる。
- `gemini/settings.json` を作り、フック (`BeforeTool` で `adr-guard claude-hook --allow-status`、`AfterTool` で `bin/prh-claude-hook`)、既定モデル (`gemini-2.5-pro`)、`truncateToolOutputThreshold` (`10000`)、テーマの自動切り替え (`autoThemeSwitching: true`)、フォルダの信頼、スキル有効化を設定する。
- `gemini/agents/` に `auditor.md` (`gemini-2.5-pro`)、`reader.md` (`gemini-2.5-flash`)、`runner.md` (`gemini-2.5-flash-lite`) を置く。本文は `.claude/agents/` の各ファイルに合わせる。
- `flake.nix` の `home.file` に、`~/.gemini/settings.json`、`~/.gemini/GEMINI.md`、`~/.gemini/agents` のシンボリックリンクを追加する。スキルは既存の `~/.agents/skills/<名前>` を共有するため追加のリンクは作らない。
- `dependencies.md` の `Install CLIs` に `gemini-cli` を、 `flake.nix` の `home.packages` に `pkgs.gemini-cli` を追加する。
- `docs/specifications.md` のリンクの表と説明を更新する。

## 実装しないこと

- `agents/skills/` の `~/.gemini/skills/` への二重リンク (`~/.agents/skills/` で共有できるため)。

## 不変条件

なし。設定ファイル、パッケージ追加、シンボリックリンクの配置だけを決める ADR であり、プログラムの振る舞いを実装しない。

## 受けいれ条件

- A1: `gemini/settings.json` が有効な JSON である。
- A2: `flake.nix` の `home.file` に `~/.gemini/settings.json`、`~/.gemini/GEMINI.md`、`~/.gemini/agents` のリンクが、`home.packages` に `pkgs.gemini-cli` が定義されている。
- A3: `dependencies.md` に `gemini-cli` が記載されている。

## テスト設計

- A1: `jq . gemini/settings.json` が終了コード 0 で通ることを確かめる。
- A2: `nix flake check --no-build` で `flake.nix` の構文と評価が通ることを確かめる。
- switch 後の手動確認: メンテナーが `sudo darwin-rebuild switch --flake ~/dotfiles#dione` を実行した後、`ls -l ~/.gemini/GEMINI.md ~/.gemini/settings.json ~/.gemini/agents` が dotfiles を指すこと、Gemini CLI 上で `/skills list` と `/agents list` に共有スキルと 3 つのサブエージェントが表示されること、および `BeforeTool` / `AfterTool` フックが想定どおり動くことを確かめる。

## トレードオフ

- `~/.gemini/settings.json` をシンボリックリンクで管理するため、Gemini CLI が対話中に `/settings` や認証方式 (`security.auth.selectedType`) を書き込もうとするとリンク先の `gemini/settings.json` が書き換わる可能性がある (Codex の `config.toml` を管理しない判断と異なるが、hooks の設定が `settings.json` に含まれるため管理対象とする)。
- `adr-guard` には Gemini CLI 専用のサブコマンドが無く、`tool_input.file_path` を読む `claude-hook` を流用している。Gemini CLI の `write_file` / `replace` の入力 JSON との適合は実機での動作確認が必要である。
- `GEMINI.md` は `.claude/CLAUDE.md` および `codex/AGENTS.md` と手で同期する必要がある。

## 参考文献

- [Gemini CLI settings](https://geminicli.com/docs/cli/settings/)
- [Gemini CLI Subagents](https://geminicli.com/docs/core/subagents/)
- [Gemini CLI Hooks reference](https://geminicli.com/docs/hooks/reference/)
- [Gemini CLI Agent Skills](https://geminicli.com/docs/cli/skills/)
- [Gemini CLI File system tools reference](https://geminicli.com/docs/tools/file-system/)
- dotfiles の [ADR 0111](0111-claude-agents-in-dotfiles.md)、[ADR 0114](0114-codex-agents-md.md)、[ADR 0115](0115-codex-adr-guard-hook.md)、[ADR 0117](0117-codex-model-roles.md)、[ADR 0118](0118-split-instructions-into-skills.md)
