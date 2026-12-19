# ADR 0176: Antigravity の tier1 を Gemini 4 Carbon に改める

Status: accepted

## 文脈

[ADR 0168](0168-define-human-and-agent-tier-devices.md) は、Antigravity の `tier1` を `Gemini 4 Neon` (`model: flash`) とし、`Gemini 4 Carbon` が必要な場面だけ呼び出し側が明示で `Carbon` (`pro`) を指示する運用にした。
しかし、`tier1` は厳密な監査、高難度の精読、複雑な設計、および難解な原因究明を担う最上位ティアであり、監査や設計のたびに手動で `Carbon` を指定し直す運用では、指定漏れによって `Neon` のまま実行されるおそれがある。

2026-12-19 に、指示者は、Antigravity の `tier1` を既定で `Gemini 4 Carbon` にするよう求めた。
そこで、`antigravity/agents/tier1.md`、`gemini/GEMINI.md`、監査スキル、および仕様書における Antigravity の `tier1` 設定を `Gemini 4 Carbon` (`pro`) に改める。

## 調査した事項

- `antigravity/agents/tier1.md:9` の frontmatter は `model: flash` を設定している。Antigravity のカスタムサブエージェント仕様では、`pro` が上位モデルに対応し、[ADR 0152](0152-antigravity-model-tiers.md) では `Gemini 4 Carbon` に `model: pro` を割り当てていた。
- `gemini/GEMINI.md:124` と `:131` は、Antigravity の `tier1` を `Gemini 4 Neon` (`flash`) とし、`Gemini 4 Carbon` が必要なときは `Carbon` (`pro`) で実行するよう明示で指示する旨を記している。
- `agents/skills/security-audit/SKILL.md:28` と `agents/skills/conformance-audit/SKILL.md:140` は、`tier1` が既定で `Gemini 4 Neon` を使う前提で `Carbon` (`pro`) の明示指示を求めている。
- `docs/specifications.md:324` は Antigravity の `tier1` について `Gemini 4 Neon` (`flash`) と明示指示の運用を記している。

## 実装すること

1. `antigravity/agents/tier1.md:9` の `model: flash` を `model: pro` に改める。
2. `gemini/GEMINI.md:124` と `:131` にある Antigravity の `tier1` の割り当てを `Gemini 4 Carbon` (`pro`) に改め、「`Gemini 4 Carbon` が必要なときは `Carbon` (`pro`) で実行するよう明示で指示する」の記述を削除する。
3. `agents/skills/security-audit/SKILL.md:28` と `agents/skills/conformance-audit/SKILL.md:140` から、Antigravity の `tier1` に `Carbon` (`pro`) を明示で指示する行を削除する（Antigravity の `tier1` が `Gemini 4 Carbon` で推論の強さは既定である旨に揃える）。
4. `docs/specifications.md:324` の Antigravity の `tier1` の記述を `Gemini 4 Carbon` (`pro`) に改め、本 ADR へのリンクを足す。
5. [ADR 0168](0168-define-human-and-agent-tier-devices.md) の `Status:` 行に、Antigravity の `tier1` のモデル割り当てを本 ADR で改めた旨の `superseded` 記録を追記する。

## 実装しないこと

- Antigravity の `tier2` と `tier3` のモデル割り当て（[ADR 0175](0175-gemini-helium-for-tier2-and-tier3.md) で扱う `Gemini Helium (High)` と `(Minimal)`）は変えない。
- Claude Code、Codex、および Gemini CLI のモデル割り当ては変えない。

## 不変条件

なし。
Antigravity の `tier1` に割り当てるモデル設定と説明文だけを改める ADR であり、プログラムの入力に対して成り立つ性質を書けないためである。

## 受けいれ条件

- A1: `antigravity/agents/tier1.md` の `model` が `pro` である。
- A2: `gemini/GEMINI.md:124` と `:131`、`agents/skills/security-audit/SKILL.md`、`agents/skills/conformance-audit/SKILL.md`、および `docs/specifications.md:324` が Antigravity の `tier1` を `Gemini 4 Carbon` (`pro`) としており、`Neon` と明示指示の記述が残っていない。
- A3: [ADR 0168](0168-define-human-and-agent-tier-devices.md) の `Status:` 行が更新され、`~/.local/bin/adr-guard check-status`、`links`、および `prh` が通る。

## テスト設計

- A1: `rg -n '^model:' antigravity/agents/tier1.md` が `model: pro` を返すことを確かめる。
- A2: `rg -n 'Gemini 4 Neon|明示で指示|明示指定' gemini/GEMINI.md agents/skills/security-audit/SKILL.md agents/skills/conformance-audit/SKILL.md docs/specifications.md` が 0 件であることを確かめる。
- A3: `~/.local/bin/adr-guard check-status`、`check-numbers`、`links`、および `prh --rules ~/dotfiles/prh/prh.yml` を実行して通ることを確かめる。

## トレードオフ

Antigravity の `tier1` を既定で `Gemini 4 Carbon` にすることで、監査や高難度の設計と精読で呼び出すたびにモデルを手動で切り替え忘れるリスクを無くせる。

一方で、`tier1` の実行ごとに `Gemini 4 Carbon` のクオータを消費する。
`tier2` と `tier3` を `Gemini Helium` に保ち、[ADR 0169](0169-device-routing-and-escalation.md) の下位ティア優先で `tier1` へのエスカレーションを難題と監査に絞ることで、消費を抑える。

## 参考文献

- [ADR 0152](0152-antigravity-model-tiers.md): Antigravity のモデルの大中小を Carbon、Neon、Hydrogen に定め、フックのステータス行編集を通す
- [ADR 0168](0168-define-human-and-agent-tier-devices.md): human-device と三種のエージェントティアを定義し、サブエージェント名を tier1、tier2、tier3 に改める
- [ADR 0169](0169-device-routing-and-escalation.md): デバイス間のルーティングと段階的エスカレーションの基準を定める
- [ADR 0175](0175-gemini-helium-for-tier2-and-tier3.md): Antigravity の tier2 と tier3 を Gemini Helium High と Minimal に改める
