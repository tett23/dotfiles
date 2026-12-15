# ADR 0152: Antigravity のモデルの大中小を Carbon、Neon、Hydrogen に定め、フックのステータス行編集を通す

Status: superseded [{"part":"実装すること (Antigravity のモデル対応を Neon、Hydrogen、Hydrogen に改め、サブエージェント名を tier1、tier2、tier3 とする)","by":["docs/adr/0168-define-human-and-agent-tier-devices.md"]}]

## 文脈

[ADR 0151](0151-antigravity-config.md) で Antigravity の設定を追加した際、`gemini/GEMINI.md` の「モデルの使い分け」は `pro` 相当以上や `flash` 系といった抽象的な表記にしていた。
その後、指示者からモデルの大中小を **Hydrogen**、**Carbon**、**Neon** にし、Claude Code (`.claude/CLAUDE.md`) や Codex (`codex/AGENTS.md`) のモデルの使い分けに合わせるよう頼まれた。

あわせて、[ADR 0151](0151-antigravity-config.md) の実装を `switch` 後に動かしたところ、コミット済み ADR の `Status:` 行だけを `edit_file` で変更しても `bin/adr-guard-antigravity-hook` が拒否することが分かった。
そのため、`f584938` で先に入れた `Edit`、`MultiEdit`、`Write` (`content` 付き) への変換をこの ADR で定義して追認する。

## 調査した事項

- Antigravity のモデル解説 (`https://antigravity.google/docs/models.md`) および公式ブログ (`gemini-4-carbon-in-google-antigravity`、`gemini-4-neon-in-google-antigravity`、`gemini-4-hydrogen-in-google-antigravity`) を確認した。`Gemini 4 Carbon` が最上位 (strongest model)、`Gemini 4 Neon` が中位 (frontier intelligence with fast completion)、`Gemini 4 Hydrogen` が軽量実行向け (everyday coding and executor) である。
- カスタムサブエージェント仕様 (`https://antigravity.google/docs/subagents.md`) では、YAML frontmatter の `model` 欄には `inherit`、`flash`、`pro` のみが記載されており、`Gemini 4 Carbon` などのモデル表示名を直接指定する仕様は記載されていない。
- `adr-guard claude-hook --allow-status` (`adr-guard 0.13.1`) に実コマンドで入力を与えて確かめたところ、次のとおりだった。
  - `tool_name` が `"Edit"` (`old_string` と `new_string`)、`"MultiEdit"` (`edits` 配列)、`"Write"` (`content` 付き) で `Status:` 行だけを変える入力は終了コード 0 で通り、本文を変える入力は終了コード 2 で拒否される。
  - `content` を持たない `"Write"` は、`Status:` 行だけの変更でも終了コード 2 で拒否される。

## 実装すること

- `gemini/GEMINI.md` の「モデルの使い分け」を更新し、Claude Code と Codex の使い分けに対応させて、Antigravity のモデルの大中小を次のように定める。
  - 既定のモデル (Claude の Opus 相当): `Gemini 4 Carbon`
  - `auditor` (大、Claude の Fable 相当): `Gemini 4 Carbon` (`antigravity/agents/auditor.md` は `pro`)
  - `reader` (中、Claude の Sonnet 相当): `Gemini 4 Neon` (`antigravity/agents/reader.md` は `flash`)
  - `runner` (小、Claude の Haiku 相当): `Gemini 4 Hydrogen` (`antigravity/agents/runner.md` は `flash`)
- `antigravity/agents/*.md` の `model` 欄は `subagents.md` 仕様どおり `auditor` を `pro`、`reader` と `runner` を `flash` のまま保つ。
- `bin/adr-guard-antigravity-hook` は、`toolCall.name` と `toolCall.args` に応じて `Edit` (`Target` と `Replacement`)、`MultiEdit` (`Edits`)、`Write` (`Content` があり `Append` が `true` でない場合) へ変換して `adr-guard claude-hook --allow-status` に渡す (`f584938` の実装を追認する)。
- `docs/specifications.md` の Antigravity の記述に、`Gemini 4 Carbon`、`Gemini 4 Neon`、`Gemini 4 Hydrogen` の割り当てと `Edit`、`MultiEdit`、`Write` の変換を反映する。
- [ADR 0151](0151-antigravity-config.md) のステータスを `superseded [{"part":"実装すること (bin/adr-guard-antigravity-hook の変換と gemini/GEMINI.md のモデル表記)","by":["docs/adr/0152-antigravity-model-tiers.md"]}]` にする。

## 実装しないこと

- `antigravity/agents/*.md` の `model` 欄に `Gemini 4 Carbon` などの表示名や未確認のモデル識別子を書くこと (`subagents.md` の仕様外のため)。
- Gemini CLI (`gemini/settings.json`、`gemini/agents/*.md`、`gemini/GEMINI.md` 内の `gemini-2.5-*`) のモデル設定を変えること。

## 不変条件

- I1: `bin/adr-guard-antigravity-hook` は、コミット済み ADR の本文を変更する `edit_file` (`Target` と `Replacement`、または `Edits`) または `write_file` (`Content`) に対し、終了コード 0 で `decision` が `"deny"` の JSON を標準出力に返す。
- I2: `bin/adr-guard-antigravity-hook` は、コミット済み ADR の `Status:` 行だけを変更する `edit_file` (`Target` と `Replacement`、または `Edits`) または `write_file` (`Content`) に対し、終了コード 0 で `{"decision":"allow"}` を標準出力に返す。

境界の入力:

| 入力 | 期待 | 不変条件 |
| --- | --- | --- |
| `edit_file` (`Target` / `Replacement`) で `Status:` 行だけを変更 | 終了コード 0、`{"decision":"allow"}` | I2 |
| `edit_file` (`Target` / `Replacement`) で見出しなど本文を変更 | 終了コード 0、`decision: "deny"` | I1 |
| `edit_file` (`Edits` 配列) で `Status:` 行だけを変更 | 終了コード 0、`{"decision":"allow"}` | I2 |
| `write_file` (`Content`) で `Status:` 行だけを変更 | 終了コード 0、`{"decision":"allow"}` | I2 |

## 受けいれ条件

- A1: `zsh/tests/antigravity-hooks.test.zsh` が `I1` と `I2` のケースを含む全 22 件を通す。
- A2: `gemini/GEMINI.md` と `docs/specifications.md` に Antigravity の大 (`Gemini 4 Carbon`)、中 (`Gemini 4 Neon`)、小 (`Gemini 4 Hydrogen`) の対応が書かれ、`antigravity/agents/*.md` の `model` が `pro` と `flash` に保たれている。
- A3: [ADR 0151](0151-antigravity-config.md) のステータスが `superseded` に更新されている。

## テスト設計

- A1: `zsh zsh/tests/antigravity-hooks.test.zsh` を実行し、全 22 件の通過を確かめる。
- A2: `gemini/GEMINI.md`、`antigravity/agents/*.md`、`docs/specifications.md` を確認し、`prh` と `adr-guard links` を確かめる。
- A3: `rg -n '^Status:' docs/adr/0151-antigravity-config.md` と `adr-guard check-status`、`adr-guard trace docs/adr/0151-antigravity-config.md` を確かめる。

## トレードオフ

- Antigravity のサブエージェント定義ファイル側ではティア (`pro`、`flash`) のみを指定するため、`Gemini 4 Carbon`、`Gemini 4 Neon`、`Gemini 4 Hydrogen` の厳密な使い分けは `gemini/GEMINI.md` の指示とプロンプトの運用に依存する。

## 参考文献

- [Antigravity Choose a model](https://antigravity.google/docs/models)
- [Antigravity Custom subagents](https://antigravity.google/docs/subagents)
- [Gemini 4 Carbon and /swarm](https://antigravity.google/blog/gemini-4-carbon-in-google-antigravity)
- [Gemini 4 Neon in Google Antigravity](https://antigravity.google/blog/gemini-4-neon-in-google-antigravity)
- [Gemini 4 Hydrogen and Orchestrator](https://antigravity.google/blog/gemini-4-hydrogen-in-google-antigravity)
- dotfiles の [ADR 0111](0111-claude-agents-in-dotfiles.md)、[ADR 0117](0117-codex-model-roles.md)、[ADR 0151](0151-antigravity-config.md)
