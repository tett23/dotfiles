# ADR 0170: ADR の作成と実装を、指定がなければサブエージェントで行う決まりを共通指示に足す

Status: proposed

## 文脈

現行の共通指示と `adr` スキルは、ADR の作成と実装でサブエージェントの扱いが分かれている。
採択済み ADR の実装は ADR ごとにサブエージェントへ任せる ([ADR 0157](0157-scope-context-during-adr-implementation.md)) 一方、ADR の作成は「サブエージェントに書かせず、既定のモデルで書く」と禁じている。

しかし、調査、ADR の起案、実装、および検査を一連のセッションで進めると、親エージェントのコンテキストが調査資料や試行錯誤で消費されやすい。
2026-12-15 に、指示者は、ADR を作成するときも実装するときも、指示者の指定がなければサブエージェントで行う旨を共通指示に追加するよう求めた。

そこで、共通指示の「ADR（docs/adr/）」の節にこの既定方針を明記し、相反する現行の記述を共通指示、`adr` スキル、および仕様書から取り除いて整合させる。

## 調査した事項

- 三つの共通指示 (`.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md`) には、次の四か所に ADR の作成または実装とサブエージェントに関する記述がある。
  - 「スキル」表の `adr` 行 (`.claude/CLAUDE.md:19`、`codex/AGENTS.md:19`、`gemini/GEMINI.md:19`): 「ADR は既定のモデルでパラグラフライティングに従って書く。提案はリポジトリごとに一つの worktree にまとめ、実装は ADR ごとにサブエージェントへ任せる。」と記している。
  - 「ADR（docs/adr/）」の節 (`.claude/CLAUDE.md:35–44`、`codex/AGENTS.md:35–44`、`gemini/GEMINI.md:35–44`): コミット済み ADR の変更不可、レビュー前の非コミット、測定条件の扱い、チャットでの ADR 表記を定めるが、サブエージェントで作成と実装を行う方針は書かれていない。
  - 「モデルの使い分け」の本文 (`.claude/CLAUDE.md:128`、`codex/AGENTS.md:129`、`gemini/GEMINI.md:128`): 「ADR、設計の判断、指示者への報告は Opus (または既定のモデル) で行う」と記している。
  - 「任せるときの決まり」の箇条 (`.claude/CLAUDE.md:138`、`codex/AGENTS.md:139`、`gemini/GEMINI.md:138`): 「ADR はサブエージェントに書かせず、既定のモデルで書く。」と記している。
- `agents/skills/adr/SKILL.md:10` は「ADR は、サブエージェントに書かせず、既定のモデルで書く。」と記している。
- `agents/skills/adr/references/implementation.md:15` と `:28` は、採択済み ADR の実装を単独でも一括でも ADR ごとにサブエージェントに任せ、サブエージェントを起動できない場合は理由を示してリポジトリの指示に従って進めることを定めている。
- 既存のモデル固定サブエージェント定義のうち、書き込み権限を持つのは `.claude/agents/reader.md:4–5` (`sonnet`)、`gemini/agents/reader.md:5–13` (`gemini-2.5-flash`)、および `antigravity/agents/reader.md:4–11` (`flash`) の `reader` であり、`auditor` と `runner` には編集ツールが無い (提案中の [ADR 0168](0168-define-human-and-agent-tier-devices.md) ではこれらを順に `tier2`、`tier1`、`tier3` に改め、Claude Code の `tier2` を `opus`、Antigravity の `tier1`〜`tier3` を `Neon`、`Hydrogen`、`Hydrogen` に変更する)。Claude Code と Codex では既定モデルを継ぐ汎用サブエージェントを起動でき、Antigravity では `self` サブエージェントが存在する。
- 仕様書の ADR 節 (`docs/specifications.md:284–290`) には「ADR は既定のモデルで書く」との制限は無く、一括実装での委任 ([ADR 0157](0157-scope-context-during-adr-implementation.md)) と共通指示へ残す項目 ([ADR 0122](0122-move-adr-rules-into-skill.md)) が書かれている。

## 実装すること

1. `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「ADR（docs/adr/）」の節 (37 行の直後) に、次の一文を追加する。

   `ADR の作成と実装は、指示者の指定がなければサブエージェントで行う（サブエージェントを起動できない環境では理由を示して親エージェントが進める）。`

2. 上の三つの共通指示で矛盾する次の箇所を改める。
   - 「スキル」表の `adr` 行の「ADR は既定のモデルでパラグラフライティングに従って書く。」を、「ADR の作成と実装は指定がなければサブエージェントで行い、ADR はパラグラフライティングに従って書く。」に改める。
   - 「モデルの使い分け」の本文 (`.claude/CLAUDE.md:128`、`codex/AGENTS.md:129`、`gemini/GEMINI.md:128`) の「ADR、設計の判断、指示者への報告は…で行う。」から「ADR、」を除き、「設計の判断と指示者への報告は…で行う。」とする。
   - 「任せるときの決まり」の「ADR はサブエージェントに書かせず、既定のモデルで書く。」(`.claude/CLAUDE.md:138`、`codex/AGENTS.md:139`、`gemini/GEMINI.md:138`) を削除する。
3. `agents/skills/adr/SKILL.md:10–11` を、次の二行に改める。
   - 10 行: `ADR の作成と実装は、指示者の指定がなければサブエージェントで行う（起動できない環境では理由を示して親エージェントが進める）。`
   - 11 行: `ADR に書く事実は、根拠のコマンドと出力が返ったものだけにする。`
4. `docs/specifications.md:284–290` に、指示者の指定がなければ ADR の作成と実装をサブエージェントで行う決まりと本 ADR へのリンクを追記する。

## 実装しないこと

- コミット前に `Status: proposed` で人間のレビューを待つ規則、およびコミット済み ADR の変更不可の規則は変えない。
- 親エージェントが ADR の前提、受けいれ条件、差分、および根拠のコマンド出力 (`file:line` と数値) を確認し、報告前に `close-reading` スキルで精読して指摘を直す手順 ([ADR 0145](0145-terse-subagent-reports.md)、[ADR 0157](0157-scope-context-during-adr-implementation.md)) は変えない。
- `.claude/agents/`、`codex/agents/`、`gemini/agents/`、`antigravity/agents/` のツール権限やモデル割り当て自体は変えない。

## 不変条件

なし。
共通指示と `adr` スキルにおける作業委任の既定方針だけを定める ADR であり、プログラムの入力に対して成り立つ性質を書けないためである。

## 受けいれ条件

- A1: `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「ADR（docs/adr/）」の節に「実装すること」の 1 の文が一致して含まれている。
- A2: `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md`、および `agents/skills/adr/SKILL.md` に「ADR はサブエージェントに書かせず」および「ADR、設計の判断」の記述が残っていない。
- A3: `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「スキル」表の `adr` 行が三つのファイルで一致し、`agents/skills/adr/SKILL.md` の文言と矛盾しない。
- A4: `docs/specifications.md` に本 ADR へのリンクがある。

## テスト設計

- A1、A2: `rg -n 'ADR はサブエージェントに書かせず|ADR、設計の判断|ADR の作成と実装は、指示者の指定がなければサブエージェントで行う' .claude/CLAUDE.md codex/AGENTS.md gemini/GEMINI.md agents/skills/adr/SKILL.md` を実行し、禁止文が 0 件かつ新規定が全 4 ファイルに 1 件ずつあることを確かめる。
- A3: 三つの共通指示ファイルの `| \`adr\` |` 行を `rg` で抽出し、三行が一致することを確かめる。
- A4: `adr-guard links` を実行し、仕様書および ADR 間のリンクが有効であることを確かめる。

## トレードオフ

ADR の作成も実装と揃えて既定でサブエージェントへ委ねることで、長い調査ログや草案作成の中間文脈を親エージェントから切り離せる。
また、並列に複数の ADR を起案または実装する場面でも、同じ手順で分割しやすくなる。

一方で、サブエージェントが執筆した ADR には根拠不足や段落構成の乱れが混じりうる。
この点は、親エージェントが設計判断と受けいれ条件の妥当性を確かめ、根拠のコマンドと出力が揃った事実だけを残し、報告前に `close-reading` スキルで精読する既存の決まり ([ADR 0145](0145-terse-subagent-reports.md)、[ADR 0157](0157-scope-context-during-adr-implementation.md)) で補う。
また、モデル固定の軽量サブエージェントではなく既定モデル級の推論で ADR を起案したい場合や、サブエージェントを起動できない環境では、既定モデルを継ぐ汎用サブエージェントを使うか、理由を示して親エージェントが直接行う。

## 参考文献

- [ADR 0122](0122-move-adr-rules-into-skill.md): ADR の決まりの詳細をスキルに移す
- [ADR 0145](0145-terse-subagent-reports.md): サブエージェントの報告と、指示者への報告を削る
- [ADR 0157](0157-scope-context-during-adr-implementation.md): ADR の実装で読む資料とログを必要な範囲に絞る
