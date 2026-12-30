# ADR 0180: Antigravity の tier2 を Gemini 4 Neon の既定 effort に改める

Status: proposed

## 文脈

これまで Antigravity における `tier2` のモデル割り当ては、[ADR 0168](0168-define-human-and-agent-tier-devices.md) で定めた `Gemini 4 Hydrogen` から [ADR 0175](0175-gemini-helium-for-tier2-and-tier3.md) によって `Gemini Helium (High)` に改められていた。
[ADR 0175](0175-gemini-helium-for-tier2-and-tier3.md) は、あわせて `tier3` を `Gemini Helium (Minimal)` とし、推論の強さ (`effort`) は各モデルの既定値を用いるという原則に対する Gemini 向けの例外を設けた。
その後、[ADR 0176](0176-antigravity-tier1-to-carbon.md) は `tier1` を `Gemini 4 Neon` から `Gemini 4 Carbon` の既定 `effort` に改めた。

こうした経緯のもとで、2026-12-30 に指示者から、Gemini (Antigravity) の `tier2` を `Gemini 4 Neon` の既定 `effort` に上げるよう依頼があった。
標準的な分析、調査、設計、実装、および精読を担う `tier2` を `Gemini 4 Neon` に引き上げるとともに、`tier2` に設けていた `High` の `effort` 例外を外してモデルの既定値へ戻す必要がある。

そこで、`gemini/GEMINI.md`、`antigravity/agents/tier2.md`、および `docs/specifications.md` における Antigravity の `tier2` 設定と `effort` 例外の範囲を更新し、[ADR 0175](0175-gemini-helium-for-tier2-and-tier3.md) のステータスを改める。

## 調査した事項

2026-12-30 に、`/Users/tett23/dotfiles/.worktrees/adr-proposals` (`6b1ecd4`) 内の設定ファイル、仕様書、および既存 ADR を確認した結果は次のとおりである。

- `gemini/GEMINI.md:124` は Antigravity の既定モデルを `Gemini 4 Carbon` と定めている。同 `:125` は、Antigravity の対応を `tier1` が `Gemini 4 Carbon` (`pro`)、`tier2` が `Gemini Helium (High)`、`tier3` が `Gemini Helium (Minimal)` とし、既定 `effort` 原則の Gemini 向け例外として `tier2` に `High`、`tier3` に `Minimal` を使い分ける (`tier1` と Gemini CLI は各モデルの既定値を使う) と記している。また、同 `:132` の「任せるときの決まり」も `tier2` の Antigravity 対応を `Gemini Helium (High)` と記している。
- `antigravity/agents/tier2.md:11` の YAML frontmatter は `model: flash` を設定している。本文の `:14` には `(docs/adr/0111, 0175: Antigravity では Gemini Helium (High) を使う)` と書かれている。
- [ADR 0152](0152-antigravity-model-tiers.md) (`docs/adr/0152-antigravity-model-tiers.md:15–16`, `:26`) は、`Gemini 4 Neon` を中位モデルと位置づけている。同 ADR が確認したカスタムサブエージェント仕様では、YAML frontmatter の `model` 欄に `inherit`、`flash`、`pro` のみが記載されており、中位モデル (`Gemini 4 Neon`) には `model: flash` を割り当てていた。
- `docs/specifications.md:327` は Antigravity のモデルについて、既定と `tier1` が `Gemini 4 Carbon` (`pro`)、`tier2` が `Gemini Helium (High)` (`flash`)、`tier3` が `Gemini Helium (Minimal)` (`flash`) とし (`effort` を既定値にする原則の Gemini 向け例外)、[ADR 0175](0175-gemini-helium-for-tier2-and-tier3.md) を含む関連 ADR を引いている。
- 共通指示 3 ファイル (`.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md`) の「### デバイスの定義と使い分け」小節 (15–37 行) は、`diff -u` で一致している。その 23 行目は「各エージェントティアの推論の強さ (effort) は、明示的な指定やツール固有の例外が無い限り各モデルの既定値 (デフォルト) を用いる。」と定めている。
- `docs/adr/0175-gemini-helium-for-tier2-and-tier3.md:3` の現在の `Status:` 行は `accepted` である。
- `rg -n 'Gemini Helium|0175' . --glob '!docs/adr/*'` をワークツリー内で実行したところ、`docs/adr/` 以外の一致箇所は `gemini/GEMINI.md:125`, `:132`、`antigravity/agents/tier2.md:14`、`antigravity/agents/tier3.md:12`、`docs/specifications.md:327` のみであった。
- 変更対象外の関連ファイルは現状どおり設定されている。Antigravity の `antigravity/agents/tier1.md:9` は `model: pro`、`tier3.md:9` は `model: flash` で `:12` に `Gemini Helium (Minimal)` を指定している。Gemini CLI の `gemini/settings.json:33` は `gemini-2.5-pro`、`gemini/agents/tier1.md:5` は `gemini-2.5-pro`、`tier2.md:5` は `gemini-2.5-flash`、`tier3.md:5` は `gemini-2.5-flash-lite` である。監査スキル (`agents/skills/security-audit/SKILL.md:27`、`agents/skills/conformance-audit/SKILL.md:139`) は `tier1` のみを扱っている。

一方、以下の 2 点はリポジトリ内のファイルからは確認できないため未確認とする。

- 現在のツール呼び出し時に選択できるモデルの選択肢一覧。
- `Gemini 4 Neon` の既定 `effort` が具体的にどの水準 (`Medium`、`High` など) に当たるか。

## 実装すること

採択後に次の 4 点を更新する。

1. `gemini/GEMINI.md:125` の Antigravity における `tier2` の対応を `Gemini 4 Neon` に改め、推論の強さ (`effort`) を既定値にする原則の Gemini 向け例外は `tier3` の `Minimal` のみとし、`tier1`、`tier2`、および Gemini CLI は各モデルの既定値を使う旨に改める。あわせて `gemini/GEMINI.md:132` の「任せるときの決まり」にある `tier2` の Antigravity 表記を `Gemini 4 Neon` に改める。
2. `antigravity/agents/tier2.md:11` の frontmatter `model: flash` は [ADR 0152](0152-antigravity-model-tiers.md) の仕様制約に従って維持し、`:14` の本文注記を `(docs/adr/0111, 0180: Antigravity では Gemini 4 Neon の既定 effort を使う)` に更新する。
3. `docs/specifications.md:327` の Antigravity の記述において、`tier2` を `Gemini 4 Neon` (`flash`、既定 `effort`) に改め、Gemini 向け `effort` 例外の記述を `tier3` のみに絞り、関連 ADR の一覧に本 ADR (`[ADR 0180](adr/0180-antigravity-tier2-to-neon.md)`) へのリンクを追加する (`[ADR 0175]` は `tier3` の根拠として残す)。
4. [ADR 0175](0175-gemini-helium-for-tier2-and-tier3.md) (`docs/adr/0175-gemini-helium-for-tier2-and-tier3.md:3`) の `Status:` 行を部分置換の `superseded [{"part":"実装すること (Antigravity の tier2 のモデル割り当てと effort 例外)","by":["docs/adr/0180-antigravity-tier2-to-neon.md"]}]` に更新し、`tier3` の `Gemini Helium (Minimal)` とその `effort` 例外は維持する。

## 実装しないこと

- Antigravity の `tier1` (`Gemini 4 Carbon`、`pro`) と `tier3` (`Gemini Helium (Minimal)`、`flash` とその `effort` 例外)、および `antigravity/agents/tier1.md` と `tier3.md` は変えない。
- Gemini CLI (`gemini/settings.json`、`gemini/agents/*.md`、`gemini/GEMINI.md` 内の `gemini-2.5-*`)、Claude Code (`.claude/`)、および Codex (`codex/`) の設定とモデル割り当ては変えない。
- `antigravity/agents/tier2.md:11` の frontmatter `model: flash` は変えず、`inherit`、`flash`、`pro` 以外の未確認な識別子やモデル表示名を書き込まない ([ADR 0152](0152-antigravity-model-tiers.md))。
- 共通指示 3 ファイル (`.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md`) の 15–37 行にある「### デバイスの定義と使い分け」小節の文言は変えない (23 行目が既に「明示的な指定やツール固有の例外が無い限り各モデルの既定値 (デフォルト) を用いる」となっているため)。
- ツール呼び出し時の選択肢や `Gemini 4 Neon` の既定 `effort` 水準について、未確認の内容を推測で追記しない。

## 不変条件

なし。
Antigravity における `tier2` のモデル割り当てと推論の強さの方針だけを定める ADR であり、プログラムの入力に対して成り立つ性質を書けないためである。

## 受けいれ条件

- A1: `gemini/GEMINI.md:125` で Antigravity の `tier2` が `Gemini 4 Neon` に改められ、Gemini 向け `effort` 例外が `tier3` の `Minimal` のみに絞られている (`tier1`、`tier2`、および Gemini CLI は各モデルの既定値を使う)。あわせて `gemini/GEMINI.md:132` の「任せるときの決まり」の Antigravity 側 `tier2` 表記が `Gemini 4 Neon` に改められている。
- A2: `antigravity/agents/tier2.md:11` の frontmatter `model: flash` が保たれ、`:14` の本文注記が `(docs/adr/0111, 0180: Antigravity では Gemini 4 Neon の既定 effort を使う)` に更新されており、同ファイルに `0175` と `Gemini Helium (High)` が残っていない。
- A3: `docs/specifications.md:327` が Antigravity の `tier2` を `Gemini 4 Neon` (`flash`、既定 `effort`)、Gemini 向け `effort` 例外を `tier3` のみとして記載し、`tier3` の根拠としての `[ADR 0175]` に加えて本 ADR (`adr/0180-antigravity-tier2-to-neon.md`) へのリンクがある。
- A4: `docs/adr/0175-gemini-helium-for-tier2-and-tier3.md:3` の `Status:` 行が `superseded [{"part":"実装すること (Antigravity の tier2 のモデル割り当てと effort 例外)","by":["docs/adr/0180-antigravity-tier2-to-neon.md"]}]` に更新され、共通指示 3 ファイルの 15–37 行が一致し、`~/.local/bin/adr-guard check-status`、`check-numbers`、`links`、および変更対象 5 ファイルに対する `prh` が通る。

## テスト設計

- A1、A2、A3:
  - `rg -n '^model:' antigravity/agents/tier2.md` が `11:model: flash` を返すことを確かめる。
  - `rg -n 'Gemini Helium|0175' gemini/GEMINI.md antigravity/agents/ docs/specifications.md` が `tier3` の記載のみ (`gemini/GEMINI.md:125`、`antigravity/agents/tier3.md:12`、`docs/specifications.md:327`) を返し、`tier2` の `Gemini Helium (High)` と `antigravity/agents/tier2.md` の `0175` 参照が残っていないことを確かめる。
  - `rg -n 'Gemini 4 Neon|effort' gemini/GEMINI.md antigravity/agents/tier2.md docs/specifications.md` で、`gemini/GEMINI.md:23` の既存原則を保ちつつ `tier2` の表記が `Gemini 4 Neon` になり、Gemini 向け `effort` 例外が `tier3` のみに絞られていることを確かめる。
- A4: `diff -u` で `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の 15–37 行が一致することを確かめた上で、`~/.local/bin/adr-guard check-status`、`~/.local/bin/adr-guard check-numbers`、`~/.local/bin/adr-guard links`、および `prh --rules prh/prh.yml docs/adr/0180-antigravity-tier2-to-neon.md docs/adr/0175-gemini-helium-for-tier2-and-tier3.md gemini/GEMINI.md antigravity/agents/tier2.md docs/specifications.md` を実行してすべて終了コード 0 で通ることを確かめる。

## トレードオフ

Antigravity の `tier2` を `Gemini 4 Neon` の既定 `effort` に上げることで、標準的な分析、調査、設計、実装、および精読に `Neon` の推論能力を割り当てられる。
また、`effort` 原則に対する Gemini 向けの例外を `tier3` (`Gemini Helium (Minimal)`) のみに限定でき、`tier1` と `tier2` の双方を各モデルの既定値運用へ揃えられる。

一方で、`tier2` の実行ごとに `Gemini 4 Neon` のクオータを消費するほか、既定 `effort` の具体的な水準はモデル提供側の既定設定に委ねることになる。
さらに、`antigravity/agents/tier2.md` の frontmatter は仕様制約上 `model: flash` のままであるため、`tier2` で `Gemini 4 Neon` を使う運用は引き続き `gemini/GEMINI.md` とサブエージェント本文の指示に依存する。

## 参考文献

- [ADR 0152](0152-antigravity-model-tiers.md): Antigravity のモデルの大中小を Carbon、Neon、Hydrogen に定め、フックのステータス行編集を通す
- [ADR 0168](0168-define-human-and-agent-tier-devices.md): human-device と三種のエージェントティアを定義し、サブエージェント名を tier1、tier2、tier3 に改める
- [ADR 0175](0175-gemini-helium-for-tier2-and-tier3.md): Antigravity の tier2 と tier3 を Gemini Helium High と Minimal に改める
- [ADR 0176](0176-antigravity-tier1-to-carbon.md): Antigravity の tier1 を Gemini 4 Carbon に改める
