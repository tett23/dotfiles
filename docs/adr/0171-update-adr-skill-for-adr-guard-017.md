# ADR 0171: adr-guard 0.17.0 の機能に合わせて adr スキルを更新する

Status: accepted

## 文脈

現在の `adr` スキル (`agents/skills/adr/`) は、`adr-guard` の初期機能を前提に書かれている。
しかし、`~/.local/bin/adr-guard` (`adr-guard 0.17.0`) には、依存関係 (`depends`) の管理、`deps` によるトポロジカル順や依存グラフの取得、`context` による変更履歴の 7 列 TSV 取得、`--recursive` による基準ディレクトリ配下の横断一覧、`fix` による一括リンク修復、`--ai` による JSON 出力、および `help <subcommand>` などが備わっている。

これらがスキルに書かれていないため、エージェントは一括実装の依存順を手読みで推測したり、複数 worktree や複数リポジトリの未採択や未実装の ADR を個別に探したりする手間を負っている。
そこで、`adr-guard 0.17.0` の仕様に合わせて `adr` スキルの本文と参照文書を更新する。

## 調査した事項

- `~/.local/bin/adr-guard --version` は `adr-guard 0.17.0` を返し、`~/.local/bin/adr-guard help` および各サブコマンドのヘルプは次の機能を示している。
  - `Status:` 行では、全状態トークンの後ろに半角空白 1 つを挟んで `{"depends":[...]}`（`superseded` と `superseded-pending` は `{"changes":[...],"depends":[...]}`、`"depends"` 省略可）を書ける。`check-status` は `changes` と `depends` の構文も検査する。
  - `deps [<path>] [--reverse|--both] [--list|--graph|--order] [--depth <N>] [--unimplemented] [--scope <ディレクトリ>] [--ai]` は、`<path>` 省略時は既定で `--order`（依存先が先のトポロジカル順）、`<path>` 指定時は既定で `--list`（3 列 TSV）または `--graph` を出力する。
  - `context [--ai] <path>` は、指定 ADR とその前後の修正に関係する ADR や変更（注記や外部 URL を含む）を 7 列 TSV で出力する。`trace` は `--reverse`、`--both`、`--list`、`--graph`、`--depth <N>` を持つ。
  - `list`、`proposed`、`unimplemented` は `--recursive [--dir <ディレクトリ>] [--depth <N>]` により基準ディレクトリ配下の全リポジトリと全 worktree を重複除去して一覧できる（`unimplemented` と `deps` は `--scope <ディレクトリ>` による絞り込みも持つ）。
  - `fix [--dry-run] [--adr-links] [--broken-links] [--commits] [--ai]` は、コミット済み ADR を含むすべての ADR (`.md`) を対象に、ADR 参照、相対パスリンク切れ、および GitHub コミットハッシュを一括で検査し修正する。`links` も `--commits` を持つ。
  - `check-numbers` は作業ツリー内の 4 桁番号重複を検査し、`renumber [--dry-run]` は重複番号の振り直しとリンク更新を行う。
  - 全サブコマンドが単一行 JSON を標準出力に出す `--ai` を持ち、`help [<subcommand>] [--human|--ai]` で対象サブコマンドだけのヘルプを取得できる。
- 現行の `adr` スキルは、`agents/skills/adr/SKILL.md:29` で `adr-guard links --fix` のみ、`agents/skills/adr/references/implementation.md:5,10,45` で `unimplemented --status` と `trace --list` のみを記しており、`depends`、`deps`、`context`、`--recursive`、`--scope`、`fix`、`check-numbers`、`renumber`、`--ai`、`help <subcommand>` を記載していない (`agents/skills/adr/references/status.md`、`writing.md` も同様)。
- 仕様書の ADR 節 (`docs/specifications.md:284–290`) は一括実装の入口として `adr-guard unimplemented --status` に言及している。

## 実装すること

1. `agents/skills/adr/SKILL.md` を次のように更新する。
   - 提案中の ADR を確認する手段として `adr-guard proposed` と基準ディレクトリ横断の `--recursive [--dir <ディレクトリ>] [--depth <N>]` を記載する。
   - ADR 作成後と文書更新後の検査に、`adr-guard links --fix` に加えて `adr-guard check-status` と `adr-guard check-numbers`（重複時は `adr-guard renumber --dry-run` / `renumber`）を記載する。
   - コミット済み ADR のリンク切れやハッシュリンクを含めた一括の点検と修正に `adr-guard fix [--dry-run] [--adr-links] [--broken-links] [--commits]` を使える旨を記載する。
   - エージェントが構造化出力や仕様を確認するときは `--ai` および `adr-guard help <subcommand> --ai` を使える旨を記載する。
2. `agents/skills/adr/references/status.md` に、`Status:` 行の `{"depends":[...]}` および `{"changes":[...],"depends":[...]}` の構文、ならびに `adr-guard check-status` による構文検査の説明を追記する。
3. `agents/skills/adr/references/implementation.md` を次のように更新する。
   - 一括実装の候補列挙と依存順の決定に、`adr-guard unimplemented --status`（およびモノレポ絞り込みの `--scope <ディレクトリ>` または横断確認の `--recursive --dir <ディレクトリ>`、両者は併用不可）と `adr-guard deps --unimplemented --order` を組み合わせて使う手順を記載する。既定の依頼文も `adr-guard deps --unimplemented --order` で依存順を確かめる旨へ更新する。
   - 個別 ADR の修正履歴と依存関係を調べる手段として、`adr-guard context <path>`、`adr-guard trace`（`--reverse`、`--both`、`--graph`、`--depth`）、および `adr-guard deps <path>`（`--reverse`、`--both`、`--list`、`--graph`）を記載する。
4. `agents/skills/adr/references/writing.md` に、ADR 起案後の `adr-guard check-numbers` と `adr-guard check-status` の確認（重複時は `renumber`）を追記する。
5. `docs/specifications.md:284–290` に、`depends` と `deps`、`context`、`--recursive`、`fix` など `adr-guard 0.17.0` に合わせて `adr` スキルを更新した旨と本 ADR へのリンクを追記する。

## 実装しないこと

- `adr-guard` 本体のバイナリ仕様や CI ワークフローの検査条件自体は変更しない。
- 共通指示の「スキル」表 (`adr` 行) の簡潔な要約方針 ([ADR 0156](0156-load-skill-details-on-demand.md)、[ADR 0157](0157-scope-context-during-adr-implementation.md)) は変えない。

## 不変条件

なし。
スキルの手順書と仕様書の記述を更新する ADR であり、プログラムの入力に対して成り立つ性質を書けないためである。

## 受けいれ条件

- A1: `agents/skills/adr/references/status.md` に `depends`（`{"depends":[...]}` と `{"changes":[...],"depends":[...]}`）の構文が記載されている。
- A2: `agents/skills/adr/references/implementation.md` に `deps`（`--unimplemented --order`、`--scope`、`--reverse`、`--both`、`--graph`）、`context`、`trace` の拡張オプション、および `unimplemented` の `--recursive` / `--scope` が記載されている。
- A3: `agents/skills/adr/SKILL.md` と `writing.md` に、`check-status`、`check-numbers`、`renumber`、`fix`、`--recursive`、`--ai`、`help <subcommand>` の使い方が記載されている。
- A4: `docs/specifications.md` に本 ADR へのリンクがある。

## テスト設計

- A1、A2、A3: `rg -n 'depends|adr-guard deps|adr-guard context|--recursive|adr-guard fix|check-numbers|renumber|--ai' agents/skills/adr/` を実行し、すべての項目が各参照先ファイルに記載されていることを確かめる。
- A4: `adr-guard links` と `prh --rules ~/dotfiles/prh/prh.yml` を実行して通ることを確かめる。

## トレードオフ

`adr-guard` のサブコマンドや依存順取得 (`deps --order`) をスキルへ取り込むことで、エージェントが手作業で ADR の本文を総当たりして依存順や関連履歴を組み立てる手間と誤りを減らせる。

一方で、スキル文書にコマンド例を増やすと文量が増え、`adr-guard` の版が上がった際に追随が必要になる。
詳細なオプション一覧をすべて写さず、用途ごとの代表コマンドと `adr-guard help <subcommand> --ai` による参照導線にとどめることで、文書の肥大化と陳腐化を抑える。

## 参考文献

- `~/.local/bin/adr-guard` (`adr-guard 0.17.0`) の `help` および各サブコマンドの `help` 出力
- [ADR 0156](0156-load-skill-details-on-demand.md): 共通の指示を短くし、スキルの詳細は使う手順に絞って読む
- [ADR 0157](0157-scope-context-during-adr-implementation.md): ADR の実装で読む資料とログを必要な範囲に絞る
