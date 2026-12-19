# ADR 0174: 人間デバイスの呼称を human-device から tier0 に改める

Status: proposed

## 文脈

[ADR 0168](0168-define-human-and-agent-tier-devices.md) と [ADR 0169](0169-device-routing-and-escalation.md) は、四種のデバイスを `human-device`、`tier1`、`tier2`、`tier3` と定義した。
しかし、エージェント側を `tier1`、`tier2`、`tier3` と連番で呼ぶ一方で、人間のデバイスだけが `human-device` という別系統の名前になっており、共有スキル名 `human-device` ([ADR 0167](0167-human-device-skill.md)) とも表記が紛らわしい。

2026-12-19 に、指示者は、人間デバイスを `tier0` と呼び、スキルとしての `human-device` は手順を扱うスキル名としてそのまま維持するよう求めた。
そこで、デバイスとしての人間デバイスの呼称を `tier0` に改め、スキル名 `human-device` との区別を明確にする。

## 調査した事項

- `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` では、`human-device` が次の二通りの意味で使われている。
  - デバイス名としての用法 (19、27、31、37 行): `human-device` の定義と特性、用途、全デバイスで実行できる操作での言及、および高価デバイスの非ブロッキング原則。
  - スキル名としての用法 (13、45 行): 「`human-device` スキルに従う。」および「スキル」表の `human-device` 行。
- `agents/skills/human-device/SKILL.md` (2 行) はスキル名 `name: human-device` を持ち、`agents/skills/adr/SKILL.md`、`lean-dependencies/SKILL.md`、`close-reading/SKILL.md`、`workspace-cleanup/SKILL.md`、および `.claude/skills/sync-deps/SKILL.md` はいずれも「`human-device` スキルに従う。」とスキル名として参照している。
- `docs/specifications.md` では、87 行と 282–283 行がスキル名として `human-device` を記載し、278 行がデバイス名として `human-device` を記載している。

## 実装すること

1. `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「### デバイスの定義と使い分け」小節 (19、27、31、37 行) にあるデバイス名 `human-device` をすべて `tier0` に改め、三つのファイルで一字一句一致させる。
2. `docs/specifications.md:278` にあるデバイス名 `human-device` を `tier0` に改め、本 ADR へのリンクを足す。
3. [ADR 0168](0168-define-human-and-agent-tier-devices.md) と [ADR 0169](0169-device-routing-and-escalation.md) の `Status:` 行に、デバイス名 `human-device` を `tier0` に改めた旨の `superseded` 記録を追記する。

## 実装しないこと

- 共有スキル名 `human-device`（ディレクトリ `agents/skills/human-device/`、`SKILL.md` の `name: human-device`、`flake.nix` のリンク名、共通指示 13 行と 45 行、関連 5 スキルからの参照、および `docs/specifications.md:87, 282–283`）は変更しない。
- 各デバイスの特性、用途境界、およびルーティング基準の内容自体は変更しない。
- コミット済みの過去 ADR 本文中の `human-device` 表記は書き換えない。

## 不変条件

なし。
共通指示と仕様書におけるデバイス呼称の変更だけを定める ADR であり、プログラムの入力に対して成り立つ性質を書けないためである。

## 受けいれ条件

- A1: `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「### デバイスの定義と使い分け」小節に `human-device` が 0 件であり、`tier0` が同じ位置（19、27、31、37 行）に入って三つのファイルで一致している。
- A2: 共通指示の 13 行と 45 行、`agents/skills/human-device/SKILL.md`、`flake.nix`、および関連 5 スキルにおけるスキル名 `human-device` が維持されている。
- A3: `docs/specifications.md:278` が `tier0` と本 ADR へのリンクを持ち、[ADR 0168](0168-define-human-and-agent-tier-devices.md) と [ADR 0169](0169-device-routing-and-escalation.md) の `Status:` 行が更新されている。

## テスト設計

- A1: `diff -u` で 3 共通指示の「### デバイスの定義と使い分け」小節が一致することと、`sed -n '/^### デバイスの定義と使い分け/,/^## スキル/p'` の範囲に `human-device` が 0 件で `tier0` が含まれることを確かめる。
- A2: `rg -n 'human-device' agents/skills .claude/skills flake.nix` でスキル定義と参照の維持を確かめる。
- A3: `~/.local/bin/adr-guard check-status`、`links`、および `prh --rules ~/dotfiles/prh/prh.yml` を実行して通ることを確かめる。

## トレードオフ

人間デバイスを `tier0` と呼ぶことで、`tier0`、`tier1`、`tier2`、`tier3` という連番のデバイス階層として統一して扱え、手続のスキル名である `human-device` との取り違えを防げる。

一方で、スキル名 `human-device` とデバイス名 `tier0` で名称が分かれるほか、過去の ADR やチャット記録では `human-device` のまま残る。
`docs/specifications.md` と共通指示に役割の対応（`tier0` が指示者とメンテナーである旨）を明記しておくことで、文脈の行き違いを防ぐ。

## 参考文献

- [ADR 0167](0167-human-device-skill.md): 指示者とメンテナーを非同期の低速デバイスとして扱う human-device スキルを足す
- [ADR 0168](0168-define-human-and-agent-tier-devices.md): human-device と三種のエージェントティアを定義し、サブエージェント名を tier1、tier2、tier3 に改める
- [ADR 0169](0169-device-routing-and-escalation.md): デバイス間のルーティングと段階的エスカレーションの基準を定める
