# ADR 0173: LSP と rg を併用しコーディング規約をまとめた coding スキルを足す

Status: proposed

## 文脈

現在の共通指示 (`.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md`) は、「実装方針」の節および「ツール」の節の一部 (`sed, awk, make`、`find, grep`) にコーディングとスクリプト作成の約束を直接抱えている。
しかし、コード編集時のトークン消費を抑えるための調査手段、とくに LSP（定義ジャンプ、参照検索、シンボル一覧、型確認、診断）と `rg` / `grep` の使い分けは整理されておらず、既存のコーディング規約もすべての会話で共通指示の先頭に読み込まれている。

コード調査で `rg` だけに頼ると、同名シンボル、コメント、テスト名、文字列リテラルまで拾ってしまい、不要なファイル読み込みや往復でコンテキストを消費しやすい。
一方で、LSP を全面強制して `rg` を禁じると、設定ファイルや文書、ログ文字列、LSP 未導入や構文エラー中のコードが追えなくなる。
あわせて、共通指示を短く保ちつつ必要な場面で読ませる方針 ([ADR 0118](0118-split-instructions-into-skills.md)、[ADR 0156](0156-load-skill-details-on-demand.md)) に沿って、既存のコーディング規約もスキルへ切り出すのが望ましい。

そこで、LSP 優先と `rg` / `grep` 併用の指針および既存のコーディングとスクリプト作成の約束をまとめた共有スキル `coding` (`agents/skills/coding/SKILL.md`) を新設し、共通指示の「実装方針」等の該当記述をそこへ移す。

## 調査した事項

- `.claude/CLAUDE.md:112–155`、`codex/AGENTS.md:112–156`、`gemini/GEMINI.md:112–155` のうち、`.claude/CLAUDE.md` と `gemini/GEMINI.md` は 112–155 行が完全に一致しており、`codex/AGENTS.md` は `### Python` の末尾に「ファイルに Python を書き出さない。ツールとして使うのはよい。」の一行だけを追加している (`diff -u` で確認)。
  - `## ツール` のうち、`### sed, awk, make` (116–120 行) は GNU 版と BSD 版の使い分けを定め、`### find, grep` (122–125 行) はローカル調査での `fd` / `rg` 優先とコミットスクリプトでの `find` / `grep` 優先を定めている。
  - `## 実装方針` (131–155 行) は、UNIX 哲学と Simple Made Easy、ADR テスト設計のテスト先行、安易に依存を増やさず再実装する方針、`### Rust`（関数型スタイル優先、`cargo-clone-target`、`CARGO_INCREMENTAL=0`）、`### TypeScript`（クラス使用禁止）、`### Python`（コミット禁止とシェルスクリプト優先）を定めている。
- `flake.nix:75–102` は共有スキルごとに `.claude/skills/<名前>` と `.agents/skills/<名前>` の両方へシンボリックリンクを張る。
- 三つの共通指示は「スキル」の節に同じ表を持ち、スキルを増減したときは表も同じく変える決まりがある ([ADR 0127](0127-skills-table-in-shared-instructions.md))。
- `docs/specifications.md:87` は管理する共有スキルの一覧を持ち、282–285 行は共有スキルを切り出す方針を記している。

## 実装すること

1. `agents/skills/coding/SKILL.md` を新設する。前付けの `description` には、コードやスクリプトを書く、読む、直す前に読む旨を記し、本文に次の二本柱を置く。
   - **コード調査と検索の使い分け（LSP 優先、`rg` / `grep` 併用）**:
     - シンボルの定義元ジャンプ、参照検索、ファイル内アウトライン、型やシグネチャ確認、および編集中の型エラーや構文診断には LSP を優先して使い、ファイル丸読みや文字列一致のノイズによるトークン消費を抑える。
     - 設定ファイル (YAML、TOML、Nix、JSON 等)、Markdown や ADR、ログ文言やエラーメッセージ文字列、シェルスクリプト、ならびに LSP が未導入、インデックス中、構文エラー中、または動的解決で追えない箇所は `rg` (`fd`) を併用する。`rg` を使う場合も対象ディレクトリと出力件数を絞って読む。
   - **既存のコーディングとスクリプト作成の約束（共通指示からの移設）**:
     - `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の `## 実装方針`（UNIX 哲学と Simple Made Easy、テスト先行、再実装方針、`Rust`、`TypeScript`、`Python`（ファイルに Python を書き出さない規律を含む））と、スクリプト互換および検索ツール選択の規則（`### sed, awk, make` と `### find, grep`）をそのまま欠落なく移す。
2. `flake.nix` の `home.file` に `.claude/skills/coding` と `.agents/skills/coding` のリンクを足す。
3. `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` を次のように更新する。
   - 「スキル」の表に `coding` の行を足す（「使うとき」は「コードやスクリプトを書く・調べる・直す前」、「使いかた」は「シンボルや型確認は LSP を優先し、文字列や設定は `rg` を併用する。実装方針（Simple Made Easy、テスト先行、言語とスクリプト規約）に従う」とする）。
   - 「実装方針」の節全体（`### Rust`、`### TypeScript`、`### Python` を含む）と、「ツール」の節の `### sed, awk, make` および `### find, grep` を削除する（`## ツール` の先頭段落「調査では差分やログの該当箇所から読み始め…」と `### ai-chat-log` は残す）。
4. `docs/specifications.md:87` のスキル一覧に `coding` と本 ADR へのリンクを足し、282–285 行の共有スキルの記述に `coding` スキルの要点（LSP と `rg` の併用、および共通指示から移した実装方針）と本 ADR へのリンクを追記する。

## 実装しないこと

- 特定の言語サーバーの導入や設定変更（例として [ADR 0137](0137-disable-lua-lsp-plugin-for-now.md) で無効化している `lua-lsp` の再有効化など）は行わない。
- 共通指示の「ツール」の節にある調査の起点（「差分やログの該当箇所から読み始め…」）と `### ai-chat-log` ([ADR 0123](0123-context-restore-skill.md)) は残し、別スキルへ移さない。
- `coding` スキルへ移す既存の実装方針の内容（言語ごとの規則やテスト先行など）の緩和や削除は行わない。

## 不変条件

なし。
スキルの新設と共通指示内の記述の移動だけを定める ADR であり、プログラムの入力に対して成り立つ性質を書けないためである。

## 受けいれ条件

- A1: `agents/skills/coding/SKILL.md` が存在し、LSP 優先と `rg` 併用の手順、および共通指示から移した「実装方針」「`sed, awk, make`」「`find, grep`」のすべての制約が欠落なく含まれている。
- A2: `flake.nix` に `.claude/skills/coding` と `.agents/skills/coding` のリンク定義がある。
- A3: `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「スキル」表に同一の `coding` 行があり、「実装方針」「`### sed, awk, make`」「`### find, grep`」が削除され、表以外の差異が無い。
- A4: `docs/specifications.md` に `coding` スキルと本 ADR へのリンクがある。

## テスト設計

- A1: `agents/skills/coding/SKILL.md` を読み、移設前の `.claude/CLAUDE.md`（116–125、131–155 行）および `codex/AGENTS.md`（156 行）の各要件が残っていることを突き合わせる。
- A2: `rg -n 'skills/coding' flake.nix` で 2 件の定義を確かめ、評価が可能なら `nix eval --raw .#darwinConfigurations.dione.system.drvPath` で構文を確かめる。
- A3: `rg -n '## 実装方針|### sed, awk, make|### find, grep' .claude/CLAUDE.md codex/AGENTS.md gemini/GEMINI.md` が 0 件であり、`rg -n '^\| \`coding\`' .claude/CLAUDE.md codex/AGENTS.md gemini/GEMINI.md` の 3 行が一致することを確かめる。
- A4: `~/.local/bin/adr-guard links`、`check-status`、`check-numbers`、および `prh --rules ~/dotfiles/prh/prh.yml` を実行して通ることを確かめる。

## トレードオフ

実装方針とツール規則を `coding` スキルへ切り出すことで、全会話で読み込まれる共通指示を短く保ち、文書編集や一般調査だけのセッションでのコンテキスト消費を減らせる。
また、LSP 優先と `rg` 併用の指針を同じスキルに置くことで、コード調査時のファイル丸読みや誤検出によるトークン浪費を抑えられる。

一方で、エージェントがコード作業の前に `coding` スキルを読み落とすと、TypeScript のクラス禁止やテスト先行などの制約を見落とす恐れがある。
この点は、共通指示の「スキル」表に「コードやスクリプトを書く・調べる・直す前」と明記し、表の要約にも主要項目を並べることで防ぐ。

## 参考文献

- [ADR 0118](0118-split-instructions-into-skills.md): CLAUDE.md と AGENTS.md の、ときどきしか使わない節をスキルに分ける
- [ADR 0127](0127-skills-table-in-shared-instructions.md): 共通の指示に、スキルを使うときと使いかたの表を置く
- [ADR 0137](0137-disable-lua-lsp-plugin-for-now.md): Claude Code のプラグイン lua-lsp を、直るまで無効にする
- [ADR 0156](0156-load-skill-details-on-demand.md): 共通の指示を短くし、スキルの詳細は使う手順に絞って読む
