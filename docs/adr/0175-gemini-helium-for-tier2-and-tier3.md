# ADR 0175: Antigravity の tier2 と tier3 を Gemini Helium High と Minimal に改める

Status: superseded [{"part":"実装すること (Antigravity の tier2 のモデル割り当てと effort 例外)","by":["docs/adr/0180-antigravity-tier2-to-neon.md"]}]

## 文脈

[ADR 0168](0168-define-human-and-agent-tier-devices.md) は、Antigravity におけるサブエージェントのモデル対応を `tier1` に `Gemini 4 Neon`、`tier2` と `tier3` の双方に `Gemini 4 Hydrogen` と定め、推論の強さ (`effort`) は明示的な指定が無い限り各モデルの既定値を用いることとした。
その後、新たに `Gemini Helium` が利用可能になり、推論の強さとして `High` や `Minimal` を選び分けられるようになった。

標準的な調査、設計、実装、および精読を担う `tier2` と、軽量な検索やコマンド実行を担う `tier3` では、同じモデル系列でも推論の強さを分けた方が役割に適合する。
2026-12-19 に、指示者は、`tier2` を `Gemini Helium` の `High`、`tier3` を `Gemini Helium` の `Minimal` に改めるよう求めた。
あわせて、`effort` は既定値を用いる原則に対する例外として、Gemini (Antigravity) ではこの使い分けを採用する旨を記録することにした。

そこで、`gemini/GEMINI.md`、`antigravity/agents/`、および仕様書における Antigravity の `tier2` と `tier3` の対応を更新し、既定 `effort` 原則の例外を明記する。

## 調査した事項

- `gemini/GEMINI.md:124` と `:131` は、Antigravity の対応について「`tier1` が `Gemini 4 Neon`、`tier2` が `Gemini 4 Hydrogen`、`tier3` が `Gemini 4 Hydrogen` (`tier2` と `tier3` で `Hydrogen` を 2 回指定しているのは意図的) とし、`Gemini 4 Carbon` が必要なときは `Carbon` (`pro`) で実行するよう明示で指示する。推論の強さ (effort) は明示的な指定が無い限り各モデルの既定値を使う。」と記している。
- `antigravity/agents/tier1.md`、`tier2.md`、`tier3.md` の YAML frontmatter は、3 ファイルとも `model: flash` を設定している。Antigravity のカスタムサブエージェント仕様では frontmatter の `model` 欄に `inherit`、`flash`、`pro` のみが記載されており、モデル表示名と `effort` の組み合わせを直接 frontmatter に書く仕様は確認されていない ([ADR 0152](0152-antigravity-model-tiers.md))。
- 共通指示の「### デバイスの定義と使い分け」小節 (`.claude/CLAUDE.md:23`、`codex/AGENTS.md:23`、`gemini/GEMINI.md:23`) は、「各エージェントティアの推論の強さ (effort) は、明示的な指定が無い限り各モデルの既定値 (デフォルト) を用いる。」と定めている ([ADR 0168](0168-define-human-and-agent-tier-devices.md))。
- `docs/specifications.md:324` は Antigravity のサブエージェント対応として `tier2` と `tier3` に `Gemini 4 Hydrogen` (`flash`) を記載している。

## 実装すること

1. `gemini/GEMINI.md:124` と `:131` の Antigravity のモデル対応を次のように更新する。
   - `tier1` は `Gemini 4 Neon` を保ち、`tier2` を `Gemini Helium (High)`、`tier3` を `Gemini Helium (Minimal)` とする（`Gemini 4 Carbon` が必要なときは `Carbon` (`pro`) で実行するよう明示で指示する運用は維持する）。
   - `tier2` と `tier3` の使い分けとして、`effort` を既定値にする原則に対する Gemini 向けの意図的な例外を設け、`tier2` に `High`、`tier3` に `Minimal` を使う旨を明記する。
2. 共通指示の「### デバイスの定義と使い分け」小節 (`.claude/CLAUDE.md:23`、`codex/AGENTS.md:23`、`gemini/GEMINI.md:23`) の `effort` の行を「各エージェントティアの推論の強さ (effort) は、明示的な指定やツール固有の例外が無い限り各モデルの既定値 (デフォルト) を用いる。」に改め、三つのファイルで一字一句一致させる。
3. `antigravity/agents/tier2.md` と `tier3.md` について、frontmatter の `model: flash` は [ADR 0152](0152-antigravity-model-tiers.md) の仕様制約どおり維持しつつ、定義内コメントまたは本文で `tier2` が `Gemini Helium (High)`、`tier3` が `Gemini Helium (Minimal)` 担当である旨を添える（呼び出し時の指定は `gemini/GEMINI.md` に従う）。
4. `docs/specifications.md:324` の Antigravity の記述を `tier2` = `Gemini Helium (High)`、`tier3` = `Gemini Helium (Minimal)` と既定 `effort` 原則の例外に更新し、本 ADR へのリンクを足す。
5. [ADR 0168](0168-define-human-and-agent-tier-devices.md) の `Status:` 行に、Antigravity の `tier2` と `tier3` のモデル割り当てと `effort` の例外を本 ADR で改めた旨の `superseded` 記録を追記する。

## 実装しないこと

- Claude Code (`Fable`、`Opus`、`Haiku`)、Codex (`gpt-6-astra`、`gpt-6-sol`、`gpt-6-luna`)、および Gemini CLI (`gemini-2.5-*`) のモデル割り当てと既定 `effort` 運用は変えない。
- Antigravity の `tier1` (`Gemini 4 Neon`、必要時の `Carbon` 明示指示) は変えない。
- `antigravity/agents/*.md` の frontmatter `model:` 欄に、`inherit` / `flash` / `pro` 以外の未確認な識別子を書き込まない ([ADR 0152](0152-antigravity-model-tiers.md))。

## 不変条件

なし。
Antigravity におけるモデルと推論の強さの割り当て方針を定める ADR であり、プログラムの入力に対して成り立つ性質を書けないためである。

## 受けいれ条件

- A1: `gemini/GEMINI.md:124` と `:131` に `tier2` が `Gemini Helium (High)`、`tier3` が `Gemini Helium (Minimal)` である旨と、既定 `effort` 原則の例外である旨が書かれている。
- A2: `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「### デバイスの定義と使い分け」小節が三つのファイルで一字一句一致している。
- A3: `antigravity/agents/tier2.md` と `tier3.md` の frontmatter `model: flash` が保たれ、`docs/specifications.md:324` に `Gemini Helium (High)` / `(Minimal)` と本 ADR へのリンクがある。
- A4: [ADR 0168](0168-define-human-and-agent-tier-devices.md) の `Status:` 行が更新され、`~/.local/bin/adr-guard check-status`、`links`、および `prh` が通る。

## テスト設計

- A1、A3: `rg -n 'Gemini Helium|Hydrogen' gemini/GEMINI.md antigravity/agents/ docs/specifications.md` を実行し、Antigravity の旧 `Hydrogen` 指定が残っていないことと `model: flash` の維持を確かめる。
- A2: `diff -u` で 3 共通指示の「### デバイスの定義と使い分け」小節が一致することを確かめる。
- A4: `~/.local/bin/adr-guard check-status`、`check-numbers`、`links`、および `prh --rules ~/dotfiles/prh/prh.yml` を実行して通ることを確かめる。

## トレードオフ

`tier2` に `Gemini Helium (High)`、`tier3` に `Gemini Helium (Minimal)` を割り当てることで、標準的な分析と実装には十分な推論深度を与えつつ、検索や定型コマンド実行の遅延とコストを最小限に抑えられる。

一方で、全ティアで `effort` をモデルの既定値に委ねる [ADR 0168](0168-define-human-and-agent-tier-devices.md) の単純な原則に対する例外が増える。
例外を Gemini (Antigravity) の「モデルの使い分け」に限定して明記し、他ツールの既定値原則を動かさないことで、運用の見通しを保つ。

## 参考文献

- [ADR 0152](0152-antigravity-model-tiers.md): Antigravity のモデルの大中小を Carbon、Neon、Hydrogen に定め、フックのステータス行編集を通す
- [ADR 0168](0168-define-human-and-agent-tier-devices.md): human-device と三種のエージェントティアを定義し、サブエージェント名を tier1、tier2、tier3 に改める
