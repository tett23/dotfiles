# ADR 0151: Antigravity の設定を Claude Code と Codex に合わせて dotfiles で管理する

Status: superseded [{"part":"実装すること (bin/adr-guard-antigravity-hook の変換と gemini/GEMINI.md のモデル表記)","by":["docs/adr/0152-antigravity-model-tiers.md"]},{"part":"実装すること (サブエージェント名とモデル対応)","by":["docs/adr/0168-define-human-and-agent-tier-devices.md"]}]

## 文脈

Claude Code (`.claude/`)、Codex (`codex/`)、Gemini CLI (`gemini/`、[ADR 0150](0150-gemini-cli-config.md)) に続き、指示者から Antigravity 用の設定を dotfiles に追加するよう頼まれた。
既存の `gemini/` は Gemini CLI 用として残したまま、Antigravity 向けにフック、サブエージェント、ルールの整合を追加する。

## 調査した事項

Antigravity の公式ドキュメント (`customization-discovery.md`、`hooks.md`、`rules.md`、`subagents.md`) およびローカル環境で次の仕様を確認した。

- Antigravity はグローバルのカスタマイズを `~/.gemini/config/` から読み込む (`hooks.json`、`agents/<name>.md`、`rules/*.md`、`plugins/<name>/`)。
- `~/.gemini/config/` には実行時の状態 (`config.json`、`mcp_config.json`、`projects/`、`node_modules/`、`sidecars/`) が生成されるため、ディレクトリ全体ではなく個別のファイルとディレクトリをリンクする必要がある。
- Antigravity は既に `~/.agents/skills/` から共有スキルを読み込み、`~/.gemini/GEMINI.md` (`gemini/GEMINI.md` へのリンク) をグローバルルールとして読み込んでいる。
- 現在の `gemini/GEMINI.md` は既定のモデルを `gemini-2.5-pro`、サブエージェントの置き場所を `~/.gemini/agents/` のみとし、モデル表記を `reader` (`gemini-2.5-flash`) と `auditor` (`gemini-2.5-pro`) としているため、Antigravity のモデル階層 (`pro`、`flash`、`flash_lite`) や配置先 (`~/.gemini/config/agents/`) と一致しない。
- `hooks.json` はトップレベルに任意のフック名をキーとして持ち、その下に `PreToolUse` や `PostToolUse` の配列と正規表現の `matcher` を書く。
- ファイルの作成と編集のツール名は `write_file` と `edit_file` であり、フックの標準入力には camelCase の JSON (`toolCall.name`、`toolCall.args.Path`、`cwd`) が渡る。
- `PreToolUse` のフックは標準出力に `{"decision": "allow"}` または `{"decision": "deny", "reason": "..."}` の JSON を返す契約である。また、Antigravity はフックコマンドを `hooks.json` のディレクトリ (`~/.gemini/config`) で実行する。一方 `adr-guard claude-hook --allow-status` (`adr-guard 0.13.1`) は標準入力で `.tool_input.file_path` と `.cwd` を受け取り (`.cwd` が無くプロセスの作業ディレクトリが対象リポジトリ外だと検査を通す)、拒否時は標準エラーに理由を出して終了コード 2 で終わり、許可時は空出力で終了コード 0 で終わる。
- `PostToolUse` のフックは標準出力に `{}` または `{"overwriteResult": "..."}` の JSON を返す契約である (`~/.gemini/antigravity/builtin/skills/agy-customizations/docs/hooks.md`)。`overwriteResult` は直前に実行されたツールの結果を置き換える。一方 `bin/prh-claude-hook` は標準入力で `.tool_input.file_path` を受け取り、辞書の表記が見つかったとき標準エラーに指摘を出して終了コード 2 で終わり、見つからないときは空出力で終了コード 0 で終わる。
- カスタムサブエージェント (`~/.gemini/config/agents/<name>.md`) は YAML frontmatter に `name`、`description`、`tools`、`subagent`、`mainAgent`、`model` を指定できる。存在しないツール名を指定するとサブエージェントの実行が停止する既知の問題があり、Antigravity の標準ツール名は `read_file`、`edit_file`、`write_file`、`run_command`、`manage_task`、`search_web` などである。`subagents.md` の frontmatter 仕様表が示す `model` の値は `inherit`、`flash`、`pro` である。
- `.github/workflows/ci.yml` は `shellcheck` の対象スクリプトを明示列挙し、`zsh-tests` で `zsh/tests/*.test.zsh` をすべて実行する。

## 実装すること

- `antigravity/hooks.json` を作り、`adr-guard` (`PreToolUse`) と `prh-check` (`PostToolUse`) を `matcher: "^(write_file|edit_file)$"` で登録する。コマンドには `${DOTFILES:-$HOME/dotfiles}/bin/adr-guard-antigravity-hook` と `${DOTFILES:-$HOME/dotfiles}/bin/prh-antigravity-hook` を使う。
- `bin/adr-guard-antigravity-hook` (POSIX `sh`、`jq` 使用) を作る。標準入力の `toolCall.args.Path` (`/` で始まらない相対パスで `cwd` が空でなければ `${cwd%/}/$Path` として解決) と、対象パスの親ディレクトリから辿った `.git` のあるディレクトリ (無ければ入力の `cwd`) を `cwd` として `{"tool_name":"Write","tool_input":{"file_path": <パス>},"cwd": <ディレクトリ>}` へ変換して `adr-guard claude-hook --allow-status` に渡し、終了コード 0 なら `{"decision":"allow"}`、非 0 なら標準エラーの内容 (空なら既定の拒否メッセージ) を `reason` に持つ `{"decision":"deny","reason":...}` を標準出力に出して終了コード 0 で終わる。`Path` が空のとき、または `jq` か `adr-guard` が無いときは `{"decision":"allow"}` を返す。
- `bin/prh-antigravity-hook` (POSIX `sh`、`jq` 使用) を作る。標準入力の `toolCall.args.Path` (`/` で始まらない相対パスで `cwd` が空でなければ `${cwd%/}/$Path` として解決) を `{"tool_name":"Write","tool_input":{"file_path": <パス>}}` へ変換して同じディレクトリの `prh-claude-hook` に渡し、終了コード 0 なら `{}`、非 0 かつ標準エラーに出力があれば、変更自体は完了した旨と指摘内容を `overwriteResult` に持つ JSON を標準出力に出して終了コード 0 で終わる。`Path` が空のときと、`prh-claude-hook` または `jq` が無いときは `{}` を返す。
- `antigravity/agents/` に `.claude/agents/` に対応する 3 つのサブエージェント定義を置く。いずれも `subagent: true` と `mainAgent: false` を設定し、本文は `.claude/agents/` と `gemini/agents/` の各定義に合わせる。
  - `auditor.md`: `model: pro`、`tools: [read_file, run_command]`
  - `reader.md`: `model: flash`、`tools: [read_file, edit_file, write_file, run_command]`
  - `runner.md`: `model: flash`、`tools: [run_command, read_file]`
- `gemini/GEMINI.md` (`~/.gemini/GEMINI.md`) を Gemini CLI と Antigravity の両方で共用する文書として整える。先頭の HTML 注釈に Antigravity 向けも兼ねることを書き、「モデルの使い分け」の既定モデル、エージェントの配置先 (`~/.gemini/agents/` と `~/.gemini/config/agents/`)、各エージェントのモデル表記を両環境で矛盾しない記述に更新する。あわせて `.claude/CLAUDE.md` と `codex/AGENTS.md` の先頭注釈にも `gemini/GEMINI.md` を含める。
- `flake.nix` の `home.file` に `".gemini/config/hooks.json".source = link "antigravity/hooks.json";` と `".gemini/config/agents".source = link "antigravity/agents";` を追加する。
- `.github/workflows/ci.yml` の `shellcheck` に `bin/adr-guard-antigravity-hook` と `bin/prh-antigravity-hook` を追加する。
- `zsh/tests/antigravity-hooks.test.zsh` を追加する。
- `docs/specifications.md` の「設定ファイルの配置」の表とエージェント、`adr-guard`、`prh` の記述を更新する。

## 実装しないこと

- `~/.gemini/config/` 全体や `~/.gemini/config/config.json`、`mcp_config.json` を dotfiles で管理すること (実行時の状態や認証情報を含むため)。
- `antigravity/rules/` や `antigravity/AGENTS.md` を新設すること (`~/.gemini/GEMINI.md` と二重になるため)。
- `antigravity/skills/` の作成や `~/.gemini/config/skills/` への二重リンク (`~/.agents/skills/` で共有しているため)。
- プラグイン形式 (`~/.gemini/config/plugins/`) としての梱包 (フックとエージェントを直接 `~/.gemini/config/` に置くほうが `.claude/` や `codex/` と構成がそろい、有効と無効の切り替えで外れるおそれも無いため)。
- `run_command` の中での ADR や Markdown の書き換えをフックで検査すること (Claude Code や Gemini CLI と同じ範囲に留める)。

## 不変条件

- I1: `bin/adr-guard-antigravity-hook` は、`toolCall.args.Path` (相対パスなら `cwd` と結合) がコミット済み ADR の本文変更など `adr-guard claude-hook --allow-status` が拒否する対象であるとき、終了コード 0 で `decision` が `"deny"` かつ `reason` に拒否理由を含む JSON を標準出力に返す。
- I2: `bin/adr-guard-antigravity-hook` は、`adr-guard claude-hook --allow-status` が許可する入力 (新規 ADR、ADR 以外のファイル、または `Path` が空の入力) のとき、終了コード 0 で `{"decision":"allow"}` を標準出力に返す。
- I3: `bin/prh-antigravity-hook` は、`toolCall.args.Path` (相対パスなら `cwd` と結合) が Markdown ファイルであり `bin/prh-claude-hook` が辞書の表記を検出したとき、終了コード 0 で `overwriteResult` に書き込み完了の旨と指摘内容を含む JSON を標準出力に返す。
- I4: `bin/prh-antigravity-hook` は、`bin/prh-claude-hook` が指摘を出さない入力 (表記違反の無い Markdown、Markdown 以外のファイル、存在しないファイル、または `Path` が空の入力) のとき、終了コード 0 で `{}` を標準出力に返す。

境界の入力:

| 入力 | 期待 | 不変条件 |
| --- | --- | --- |
| コミット済み ADR の絶対パス (`adr-guard-antigravity-hook`) | 終了コード 0、`decision: "deny"` と `reason` あり | I1 |
| コミット済み ADR の相対パスと `cwd` (`adr-guard-antigravity-hook`) | 終了コード 0、`decision: "deny"` と `reason` あり | I1 |
| 未追跡の新規 ADR または通常ファイル (`adr-guard-antigravity-hook`) | 終了コード 0、`{"decision":"allow"}` | I2 |
| `toolCall.args` に `Path` が無い空入力 (`adr-guard-antigravity-hook`) | 終了コード 0、`{"decision":"allow"}` | I2 |
| 辞書に当たる `.md` の絶対パス (`prh-antigravity-hook`) | 終了コード 0、`overwriteResult` にファイル名と指摘を含む | I3 |
| 辞書に当たる `.md` の相対パスと `cwd` (`prh-antigravity-hook`) | 終了コード 0、`overwriteResult` に指摘を含む | I3 |
| 表記違反の無い `.md` または `.txt` (`prh-antigravity-hook`) | 終了コード 0、`{}` | I4 |
| `Path` が無い、または存在しないファイル (`prh-antigravity-hook`) | 終了コード 0、`{}` | I4 |

## 受けいれ条件

- A1: `zsh/tests/antigravity-hooks.test.zsh` が `I1`〜`I4` のすべてのケースを通す。
- A2: `jq . antigravity/hooks.json` が終了コード 0 で通る。
- A3: `antigravity/agents/` の `auditor.md`、`reader.md`、`runner.md` が有効な YAML frontmatter (`name`、`description`、`tools`、`subagent: true`、`mainAgent: false`、`model`) を持ち、`tools` に Antigravity の標準ツール名だけを書いている。
- A4: `flake.nix` の `home.file` に `.gemini/config/hooks.json` と `.gemini/config/agents` のリンクが定義され、`nix flake check --no-build` が通る。
- A5: `shellcheck --severity=warning` が `bin/adr-guard-antigravity-hook` と `bin/prh-antigravity-hook` を通す。
- A6: switch 後に Antigravity 上で `hooks.json` と 3 つのカスタムサブエージェントが有効になり、コミット済み ADR の編集拒否、Markdown 編集時の `prh` 指摘、サブエージェント呼び出しが動作する。

## テスト設計

- A1: 先に `zsh/tests/antigravity-hooks.test.zsh` を書いて失敗を確かめてから `bin/adr-guard-antigravity-hook` と `bin/prh-antigravity-hook` を実装し、実装後に `zsh zsh/tests/antigravity-hooks.test.zsh` の全件通過を確かめる。
- A2: `jq . antigravity/hooks.json` が終了コード 0 で通ることを確かめる。
- A3: `antigravity/agents/*.md` の frontmatter と `tools` を確認する。
- A4: `nix flake check --no-build` で `flake.nix` の構文と評価が通ることを確かめる。
- A5: CI (`.github/workflows/ci.yml` の `shellcheck` ジョブ) またはローカルの `shellcheck --severity=warning` で `bin/adr-guard-antigravity-hook` と `bin/prh-antigravity-hook` の終了コード 0 を確かめる。
- A6 (手動確認): メンテナーが `sudo darwin-rebuild switch --flake ~/dotfiles#dione` を実行した後、`ls -l ~/.gemini/config/hooks.json ~/.gemini/config/agents` が dotfiles を指すこと、および Antigravity の新しいセッションでコミット済み ADR の編集拒否、Markdown 編集時の `prh` 指摘、サブエージェント (`auditor`、`reader`、`runner`) の利用を確かめる。

## トレードオフ

- `runner.md` の `model` は `subagents.md` の仕様表 (`inherit`、`flash`、`pro`) に合わせて `flash` とした。`invoke_subagent` ツールの引数にある `flash_lite` が定義ファイルの frontmatter でも使えるかは未確認であり、軽量の別モデルを割り当てたい場合は実機確認のうえで切り替える。
- `PostToolUse` で `overwriteResult` を返すと元のツールの成功出力が置き換わるため、`bin/prh-antigravity-hook` の `overwriteResult` に書き込み完了の旨を含めてモデルが失敗と誤認しないようにしている。
- `gemini/GEMINI.md` は `.claude/CLAUDE.md` および `codex/AGENTS.md` と手で同期し続ける必要がある。

## 参考文献

- [Antigravity Customization discovery](https://antigravity.google/docs/customization-discovery)
- [Antigravity Hooks](https://antigravity.google/docs/hooks)
- [Antigravity Rules](https://antigravity.google/docs/rules)
- [Antigravity Custom subagents](https://antigravity.google/docs/subagents)
- dotfiles の [ADR 0078](0078-prh-dictionary-and-claude-hook.md)、[ADR 0111](0111-claude-agents-in-dotfiles.md)、[ADR 0114](0114-codex-agents-md.md)、[ADR 0117](0117-codex-model-roles.md)、[ADR 0118](0118-split-instructions-into-skills.md)、[ADR 0124](0124-invariant-and-test-naming.md)、[ADR 0130](0130-codex-prh-hook.md)、[ADR 0150](0150-gemini-cli-config.md)
