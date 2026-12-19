# ADR 0177: WCAG 2.2 AA 基準を定量化して docs/budgets.md へ追記し、手動指示時に docs/research へ報告する wcag-2-2-aa スキルを足す

Status: proposed

## 文脈

Web や GUI のフロントエンドを持つリポジトリで WCAG 2.2 Level AA 適合を保とうとしても、基準ごとにコントラスト比、最小ターゲット寸法、リフロー幅などの閾値が散らばっており、定量的な予算として管理されにくい。
また、自動計測できる定量基準と手動確認が必要な基準が混ざると、`docs/budgets.md` に偽の自動計測行を入れたり、確認漏れを起こしたりしやすい。

一方で、ブラウザ描画や実測を伴う WCAG 2.2 AA の検査を毎回の CI で実行すると、CI の実行時間が長くなりすぎる。
2026-12-19 に、指示者は、`wcag-2-2-aa` スキルを作って WCAG 2.2 AA 基準を定量化して `docs/budgets.md` に追記し、予算違反の検出は毎回 CI で回さず手動で指示したときのみ行ってレポートを `docs/research/` に入れる方針の ADR を作成するよう求めた（依頼文の `docs/badgets.md` は、標準の予算一覧のパス [ADR 0129](0129-standard-docs-layout.md) および `conformance-audit` スキルで定める `docs/budgets.md` として扱う）。

dotfiles 自体は Web UI を持たず `docs/budgets.md` も置かないため、対象リポジトリで使う共有スキルとして `agents/skills/wcag-2-2-aa/SKILL.md` を足す。

## 調査した事項

- `docs/` の一覧 (`ls -la docs/`) に `budgets.md` は無く、標準の構成では予算の一覧を `docs/budgets.md`（モノレポでは `docs/<module name>/budgets.md`）、変更可能な調査のまとめを `docs/research/` と定めている ([ADR 0129](0129-standard-docs-layout.md))。
- `agents/skills/conformance-audit/SKILL.md:35–52` は、`docs/budgets.md` の表を `| 名前 | 指標と単位 | 比較 | 値 | 計測のコマンド | ADR |` の形式とし、「比較」を `<=` または `>=`、「計測のコマンド」を標準出力の最終行に単一の数値を出すコマンドとし、予算を決める際は同じ変更で対象リポジトリの ADR の受けいれ条件にも書く決まりを定めている ([ADR 0126](0126-audit-skill.md)、[ADR 0128](0128-budget-check-in-ci.md))。
- `flake.nix:75–104` は共有スキルごとに `.claude/skills/<名前>` と `.agents/skills/<名前>` の両方へシンボリックリンクを張っている。
- W3C の WCAG 2.2 勧告（2023 年 10 月公開）における代表的な数値閾値は次のとおりである（Level AA 適合には配下の Level A 基準も含む）。
  - 1.4.3 Contrast (Minimum) (AA): 通常テキストのコントラスト比は `4.5:1` 以上、大きいテキスト（18pt / 24px 以上、または 14pt / 19px 以上の太字）は `3:1` 以上。
  - 1.4.4 Resize Text (AA): 支援技術なしで `200%` まで拡大しても内容や機能が欠落しないこと。
  - 1.4.10 Reflow (AA): 縦スクロールの内容は幅 `320 CSS px`、横スクロールの内容は高さ `256 CSS px` で不要な 2 方向スクロールが発生しないこと。
  - 1.4.11 Non-text Contrast (AA): UI コンポーネントとグラフィカルオブジェクトのコントラスト比は隣接色に対して `3:1` 以上。
  - 1.4.12 Text Spacing (AA): 行高 `1.5` 倍、段落後 `2` 倍、字間 `0.12` 倍、語間 `0.16` 倍を適用しても内容や機能が欠落しないこと。
  - 2.3.1 Three Flashes or Below Threshold (A): 1 秒間の点滅が `3` 回以下、または一般フラッシュと赤フラッシュの閾値以下（10 度視野の 10% 以下）。
  - 2.4.11 Focus Not Obscured (Minimum) (AA、WCAG 2.2 新設): キーボードフォーカスを受けた UI コンポーネントが作者作成のコンテンツで完全に隠れないこと。
  - 2.5.7 Dragging Movements (AA、WCAG 2.2 新設): ドラッグ操作を伴う機能に単一ポインタ操作の代替があること（本質的または UA 制御のものを除く）。
  - 2.5.8 Target Size (Minimum) (AA、WCAG 2.2 新設): ポインタターゲットが `24 x 24 CSS px` 以上（ただし中心から直径 `24 CSS px` の円が他ターゲットと交差しない間隔例外やインライン例外を除く）。
  - 3.2.6 Consistent Help (A)、3.3.7 Redundant Entry (A)、3.3.8 Accessible Authentication (Minimum) (AA) など、WCAG 2.2 新設基準のうち定性的な判定を含む項目は自動計測だけでなく手動確認や結合テストも必要になる。

## 実装すること

1. `agents/skills/wcag-2-2-aa/SKILL.md` を新設する。前付けの `description` には、Web や UI のアクセシビリティを WCAG 2.2 AA で設計、実装、検査するとき、`docs/budgets.md` へ WCAG 2.2 AA の予算行を追記するとき、および手動指示で予算違反を検出して `docs/research/` へレポートを書くときに読む旨を書く。本文には次の手順を含める。
   - **定量化できる基準の表**: 調査した事項の 1.4.3、1.4.4、1.4.10、1.4.11、1.4.12、2.3.1、2.4.11、2.5.7、2.5.8 について、判定閾値、単位、比較演算子（`<=` または `>=`）、および計測指標（例として違反件数 `<= 0`、またはコントラスト比や寸法の下限値）を一覧にする。
   - **`docs/budgets.md` への追記手順**: 対象リポジトリの `docs/budgets.md`（無ければ作成。モノレポでは `docs/<module name>/budgets.md`）へ、`conformance-audit` スキルの表形式（`| 名前 | 指標と単位 | 比較 | 値 | 計測のコマンド | ADR |`）に従って追記する手順を示す。計測のコマンドは標準出力の最終行に単一の数値を出す形とし、対象リポジトリの既存ツール（Playwright、axe-core、独自スクリプト等）に合わせて決める。あわせて、`conformance-audit` の決まりどおり、同じ変更で対象リポジトリの ADR の受けいれ条件にも予算を書く旨を明記する。
   - **手動指示時のみの違反検出とレポート保存**: 検査は毎回の CI には組み込まず、指示者から手動で指示されたときだけ実行する（例として `bin/budget-check --dry-run` や対象リポジトリの計測コマンドを実行し、自動で issue は立てない）。検出結果は、対象リポジトリの `docs/research/<YYYY-MM-DD>-wcag-2-2-aa.md`（モノレポでは `docs/<module name>/research/`）に、日付、対象コミット、範囲、使ったコマンド、基準ごとの実測値と合否、違反箇所、および手動確認項目をまとめて記録する。
   - **手動確認へ分ける基準**: 自動計測だけで適合を断定できない基準（例として 2.5.7 の代替操作の妥当性、3.2.6 のヘルプ配置の一貫性、3.3.7 の再入力回避、3.3.8 の認知機能テスト回避、代替テキストの意味的妥当性など）を、偽の自動予算行にせず ADR のテスト設計に手動確認手順として残す指針を示す。
2. `flake.nix` の `home.file` に `.claude/skills/wcag-2-2-aa` と `.agents/skills/wcag-2-2-aa` のリンクを足す。
3. `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「スキル」表に `wcag-2-2-aa` の行を三ファイル一致で足す（「使うとき」は「WCAG 2.2 AA の設計、`docs/budgets.md` 追記、手動検査時」、「使いかた」は「定量基準を `docs/budgets.md` へ ADR と同時に書く。毎回の CI には入れず、手動指示時に違反を検出して `docs/research/` へ書く」とする）。
4. `docs/specifications.md:87` のスキル一覧と共有スキルの説明に `wcag-2-2-aa` と本 ADR へのリンクを足す。

## 実装しないこと

- 毎回の CI ジョブへ WCAG 2.2 AA の予算計測や issue 自動起票（[ADR 0128](0128-budget-check-in-ci.md)、[ADR 0166](0166-accept-adrs-with-measured-conditions.md) の定期または push 時 CI 連携）を組み込まない。
- `dotfiles` リポジトリ自体に `docs/budgets.md` を作らない（dotfiles には Web UI が無い）。
- 特定のブラウザ自動化ツールや検査パッケージを `dotfiles` の依存関係へ追加しない。
- `bin/budget-check` の表形式や終了コード仕様を変更しない。
- WCAG 2.2 Level AAA の基準は対象に含めない。

## 不変条件

なし。
共有スキルの新設と共通指示および仕様書の更新だけを定める ADR であり、プログラムの入力に対して成り立つ性質を書けないためである。

## 受けいれ条件

- A1: `agents/skills/wcag-2-2-aa/SKILL.md` が存在し、前付けの `name` と `description`、定量基準の表、`docs/budgets.md` の表形式に沿った追記手順、ADR との同時更新ルール、手動指示時のみ違反を検出して `docs/research/` へ保存する手順、および手動確認項目との切り分けが含まれている。
- A2: `flake.nix` に `.claude/skills/wcag-2-2-aa` と `.agents/skills/wcag-2-2-aa` のリンク定義がある。
- A3: `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「スキル」表に同一の `wcag-2-2-aa` 行がある。
- A4: `docs/specifications.md` に `wcag-2-2-aa` と本 ADR へのリンクがある。

## テスト設計

- A1: `agents/skills/wcag-2-2-aa/SKILL.md` を読み、調査した事項の数値閾値、`| 名前 | 指標と単位 | 比較 | 値 | 計測のコマンド | ADR |` の形式、毎回の CI に組み込まず手動指示時に `docs/research/` へ保存する手順、および手動確認項目の分離が書かれていることを確かめる。
- A2: `rg -n 'skills/wcag-2-2-aa' flake.nix` で 2 件の定義を確かめ、`nix eval --raw .#darwinConfigurations.dione.system.drvPath` で構文を確かめる。
- A3: `rg -n '^\| \`wcag-2-2-aa\`' .claude/CLAUDE.md codex/AGENTS.md gemini/GEMINI.md` の 3 行が完全に一致することを確かめる。
- A4: `~/.local/bin/adr-guard links`、`check-status`、`check-numbers`、および `prh --rules ~/dotfiles/prh/prh.yml` を実行して通ることを確かめる。

## トレードオフ

毎回の CI から外して手動指示時のみの検出にすることで、日常の開発サイクルで CI が遅延する問題を避けられる。
また、レポートを `docs/research/` に置くことで、変更不可の `docs/audits/` と違い、同じ対象画面の調査結果を更新しながら追跡しやすい ([ADR 0129](0129-standard-docs-layout.md))。

一方で、CI で毎回検出しないため、手動検査を走らせるまでアクセシビリティの退行に気づくのが遅れる可能性がある。
定量閾値自体は `docs/budgets.md` と対象リポジトリの ADR に記録し、UI を大きく変えた節目で指示者が手動検査を指示する運用で補う。

## 参考文献

- [Web Content Accessibility Guidelines (WCAG) 2.2](https://www.w3.org/TR/WCAG22/)
- [Understanding Success Criterion 1.4.3: Contrast (Minimum)](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html)
- [Understanding Success Criterion 1.4.10: Reflow](https://www.w3.org/WAI/WCAG22/Understanding/reflow.html)
- [Understanding Success Criterion 1.4.11: Non-text Contrast](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html)
- [Understanding Success Criterion 1.4.12: Text Spacing](https://www.w3.org/WAI/WCAG22/Understanding/text-spacing.html)
- [Understanding Success Criterion 2.4.11: Focus Not Obscured (Minimum)](https://www.w3.org/WAI/WCAG22/Understanding/focus-not-obscured-minimum.html)
- [Understanding Success Criterion 2.5.7: Dragging Movements](https://www.w3.org/WAI/WCAG22/Understanding/dragging-movements.html)
- [Understanding Success Criterion 2.5.8: Target Size (Minimum)](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html)
- [ADR 0126](0126-audit-skill.md): セキュリティを監査する security-audit スキルと、ADR 違反と予算違反を監査する conformance-audit スキルを足す
- [ADR 0128](0128-budget-check-in-ci.md): CI で予算違反を見つけ、予算ごとに一つの issue にまとめる
- [ADR 0129](0129-standard-docs-layout.md): docs/ の標準のディレクトリとファイルの構成を決める
- [ADR 0166](0166-accept-adrs-with-measured-conditions.md): CI とベンチマークで確かめる受けいれ条件を待たずに採択し、満たさないときは issue を自動で立てる
