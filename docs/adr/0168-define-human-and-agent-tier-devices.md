# ADR 0168: human-device と三種のエージェントティアを定義し、サブエージェント名を tier1、tier2、tier3 に改める

Status: superseded [{"part":"実装すること (デバイス名 human-device を tier0 に改める)","by":["docs/adr/0174-rename-human-device-to-tier0.md"]},{"part":"実装すること (Antigravity の tier2 と tier3 を Gemini Helium High と Minimal にし、effort 原則の例外を設ける)","by":["docs/adr/0175-gemini-helium-for-tier2-and-tier3.md"]},{"part":"実装すること (Antigravity の tier1 を Gemini 4 Carbon に改める)","by":["docs/adr/0176-antigravity-tier1-to-carbon.md"]}]

## 文脈

これまでの共通指示は、指示者とメンテナーの役割を定めている ([ADR 0146](0146-requester-and-maintainer-terms.md))。
また、各ツールのサブエージェントは役割名 (`auditor`、`reader`、`runner`) とその用途に沿ったモデルで定義されている ([ADR 0111](0111-claude-agents-in-dotfiles.md)、[ADR 0117](0117-codex-model-roles.md)、[ADR 0150](0150-gemini-cli-config.md)、[ADR 0152](0152-antigravity-model-tiers.md))。
しかし、人間である指示者とメンテナー、および推論能力、トークン制限、実行速度の異なるエージェント群を、特性の異なる計算資源（デバイス）として統一的に捉える枠組みは無かった。

デバイスの定義とモデル割り当てを用途に揃えておかないと、二つの問題が起きる。
標準的な設計や実装まで最上位の超高推論モデルに任せると週間制限やトークン予算を急速に消費し、逆に通常の設計や分析を下位モデルに任せきりにすると見落としや手戻りが増える。
あわせて、`auditor`、`reader`、`runner` のような狭い用途名や、Antigravity で常時最上位の `Gemini 4 Carbon` をサブエージェントに割り当てる構成、特権やアクセス権限を要する作業の境界が未整理である点も改める必要がある。

そこで、指示者とメンテナー (`human-device`) と三種のエージェントティア (`tier1`、`tier2`、`tier3`) を共通指示の「原則」の節で定義し、サブエージェント名と参照箇所、および Claude Code と Antigravity のティア別モデル割り当てを更新する。

## 調査した事項

- `.claude/CLAUDE.md` (3–11 行)、`codex/AGENTS.md` (3–11 行)、`gemini/GEMINI.md` (3–11 行) の「原則」の節は、指示者とメンテナーの役割を定めている ([ADR 0146](0146-requester-and-maintainer-terms.md))。この節では、出力言語を示す先頭行の主語 (`Claude Code`、`Codex`、`Gemini`) とファイル先頭の HTML コメントを除き、6–11 行の本文が三つのファイルで完全に一致している (`diff -u` で差分なし)。
- 三つの共通指示の「スキル」表 (`close-reading`、`release`、`security-audit`、および `conformance-audit` の行: 23–24、30–31 行) と「モデルの使い分け」の節 (`.claude/CLAUDE.md:126–144`、`codex/AGENTS.md:127–145`、`gemini/GEMINI.md:126–144`) は、`auditor`、`reader`、`runner` の名前や精読、リリースの規則を載せている。`agents/skills/release/SKILL.md` (1–11 行) はタグとリリースノートの形式を定め、`agents/skills/close-reading/SKILL.md` (401–422 行) はサブエージェントへの分担を定めるが、いずれも担当するティアを明記していない。
- 各ツール向けのサブエージェント定義は次の 12 ファイルに分かれており、`flake.nix` (60、66、70、73 行) はそれぞれのディレクトリごとリンクする。
  - Claude Code (`.claude/agents/`): `auditor.md` (`model: fable`、ツール `Read, Grep, Glob, Bash`)、`reader.md` (`model: sonnet`、ツール `Read, Grep, Glob, Bash, Edit, Write`)、`runner.md` (`model: haiku`、ツール `Bash, Read, Grep, Glob`)。いずれも推論の強さ (`effort`) は指定していない。
  - Codex (`codex/agents/`): `auditor.toml` (`model = "gpt-6-astra"`、`model_reasoning_effort = "medium"`)、`reader.toml` (`model = "gpt-6-sol"`、`model_reasoning_effort = "medium"`)、`runner.toml` (`model = "gpt-6-luna"`、`model_reasoning_effort = "low"`)。`~/.codex/models_cache.json` の `default_reasoning_level` は 3 モデルとも `medium` であり、[ADR 0126](0126-audit-skill.md) の調査時点で `~/.codex/config.toml` は `model_reasoning_effort = "low"` を持つため、キーを省くと親設定の値を継ぎうる。
  - Gemini CLI (`gemini/agents/`): `auditor.md` (`model: gemini-2.5-pro`、書き込みツール無し)、`reader.md` (`model: gemini-2.5-flash`、`replace` と `write_file` あり)、`runner.md` (`model: gemini-2.5-flash-lite`、書き込みツール無し)。いずれも `effort` の指定はない。
  - Antigravity (`antigravity/agents/`): `auditor.md` (`model: pro`、ツール `read_file` と `run_command`)、`reader.md` (`model` 指定なし、ツール `read_file`、`edit_file`、`write_file`、`run_command`)、`runner.md` (`model: flash`、ツール `run_command` と `read_file`)。YAML frontmatter の `model` 欄は `inherit`、`flash`、`pro` のみを仕様とする ([ADR 0152](0152-antigravity-model-tiers.md))。
- 監査スキル (`agents/skills/security-audit/SKILL.md` と `agents/skills/conformance-audit/SKILL.md`) は監査役を `auditor` と呼び、監査前後で作業ツリーが変わっていないか 5 つの `git` コマンドで比べる手順を定めている ([ADR 0143](0143-auditor-read-only-checks.md))。なお、`conformance-audit/SKILL.md:98` と `:117` の `${{ runner.temp }}` は GitHub Actions の式であり、サブエージェント名ではない。
- 仕様書 (`docs/specifications.md:272–277`、`296–298`、`317`、`319–320`) とロードマップ (`docs/roadmap.md:18–19`) も `auditor`、`reader`、`runner` に言及している。

## 実装すること

1. `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「原則」の節 ([ADR 0146](0146-requester-and-maintainer-terms.md) の箇条書きの直後) に次の「デバイスの定義と使い分け」の小節を新設し、三つのファイルで一字一句一致させる。

   ```markdown
   ### デバイスの定義と使い分け

   #### デバイスの定義と特性

   - `human-device` (指示者とメンテナー): 応答に数時間以上かかり、短い入力には抜けや誤りが混じる非同期、超低速デバイスである。時間と認知負荷のコストが最も高い。
   - `tier1` (最高推論、監査、難題解決ティア): 最上位の超高推論モデル (例として Fable、Astra 級) が担う極低スループット、最高推論デバイスである。トークン単価と利用制限 (週間制限等) が最も厳しい。
   - `tier2` (標準設計、分析、実装ティア): 標準の主力モデル (例として Opus、Sonnet、Codex 標準級) が担う中スループット、均衡型デバイスである。一定の利用制限がある。
   - `tier3` (高速、計測、決定論ティア): 軽量高速モデル (例として Haiku、Flash、ローカルモデル) および決定論的コマンド (`rg`、`git`、コンパイラ、プロファイラ、テストランナー、GUI 操作と自動検証ツール、`adr-guard` 等) が担う超高速、低コスト、常時稼働デバイスである。
   - 各エージェントティアの推論の強さ (effort) は、明示的な指定が無い限り各モデルの既定値 (デフォルト) を用いる。

   #### 各デバイスの用途

   - `human-device` の用途: プロジェクトの目的と優先順位の最終決定、課金や契約などの金銭や法的な責任を伴う不可逆な外部操作、特権が要求される操作、エージェントがアクセス権限を得られない対象への操作、認証や物理デバイス操作などエージェントが実行できない固有の手作業、および美的および人文学的な価値判断に限定する。
   - `tier1` の用途: 厳密な監査 (セキュリティ監査、規格や仕様との適合性監査)、難易度の高い精読レビュー (`tier2` では判断が難しい複雑な仕様間整合や高難度文書の精読)、複雑な設計 (複数リポジトリにまたがる契約やコアインタフェースの設計、難度の高い ADR 策定)、`tier2` による分析や調査では調べきれなかった難解な原因究明や複雑な構造分析、形式証明 (Lean) の公理と定理の依存木の骨格設計に用いる。
   - `tier2` の用途: 基本の分析と調査 (バグ原因の切り分け、影響範囲の調査、プロファイラ結果の読み解き、GUI アプリケーションの操作による動作確認と再現調査)、標準的な精読 (ADR、仕様書、README、マニュアル等の精読レビュー)、標準的な設計 (単一モジュール内の機能設計、既存の型や枠組みに沿った ADR 作成)、確定した仕様に基づくコード実装、単体テストと結合テストの作成、リリースノートの作成、リファクタリング、CI エラー修正、末端の形式証明 (リーフ補題) の実装に用いる。
   - `tier3` の用途: コードベースや既存 ADR の機械的な検索と情報収集、プロファイラの起動と性能やメモリ計測データの採取、GUI アプリケーションの操作実行とログや画面状態の採取、ベンチマークやビルド時間の計測、フォーマット整形、構文検査と lint 実行、定型的なファイル変換と差分抽出に用いる。
   - 全デバイスで実行できる操作: リモートへの push、ブランチのマージ、タグ作成、ならびに Issue および PR の公開投稿は、`human-device` に限らずどのデバイスで実行してもよい。
   ```

2. `.claude/agents/`、`codex/agents/`、`gemini/agents/`、`antigravity/agents/` の 12 ファイルの名前、モデル設定、および説明を次のように改める。
   - `auditor.*` を `tier1.*` に、`reader.*` を `tier2.*` に、`runner.*` を `tier3.*` に改名し、`name` 欄も同じく `tier1`、`tier2`、`tier3` とする (`codex/agents/*.toml` の先頭コメントにあるファイル名参照も合わせる)。
   - モデルと推論の強さ (`effort`) は次のとおりとする。
     - Claude Code (`.claude/agents/`): `tier1.md` を `model: fable`、`tier2.md` を `model: opus` (旧 `reader.md` の `sonnet` から変更)、`tier3.md` を `model: haiku` とし、いずれも `effort` は指定せず各モデルの既定値を使う。
     - Antigravity (`antigravity/agents/`): `tier1` を `Gemini 4 Neon`、`tier2` を `Gemini 4 Hydrogen`、`tier3` を `Gemini 4 Hydrogen` に対応させ、フロントマターの `model` 欄は 3 ファイルとも `flash` とする (`tier2` と `tier3` で `Gemini 4 Hydrogen` を 2 回指定するのは意図的である)。`Gemini 4 Carbon` が必要なときは、呼び出し側または指示者が `Carbon` (`pro`) を使うよう明示で指示する。`effort` は各モデルの既定値を使う。
     - Codex (`codex/agents/`): `tier1.toml` は `gpt-6-astra`、`tier2.toml` は `gpt-6-sol`、`tier3.toml` は `gpt-6-luna` を保ち、3 ファイルとも `model_reasoning_effort = "medium"` (各モデルの既定値) に揃える。
     - Gemini CLI (`gemini/agents/`): 既存のモデル割り当て (`gemini-2.5-pro`、`gemini-2.5-flash`、`gemini-2.5-flash-lite`) と既定の `effort` を保つ。
   - 役割の説明 (`description`) と本文は次のとおり更新する。
     - `tier1`: 厳密な監査 (`security-audit` と `conformance-audit` を含む)、複雑な設計、および `tier2` で調べきれない難解な原因究明や構造分析に使う旨へ更新し、監査や調査の本文にある「コードを変えず、読んで動かして確かめるだけにする」と [ADR 0145](0145-terse-subagent-reports.md) の出力規則は残す。
     - `tier2`: 外部資料や長いログの読解、基本の分析と調査、標準的な設計、および確定仕様に基づく実装とテスト作成、リファクタリング、CI エラー修正に使う旨へ更新する。
     - `tier3`: テスト、lint、ベンチマーク、プロファイラの実行と結果の集計、`rg`、`nix search`、`mise registry`、`gh` 等による検索や確認、および定型的な状態採取に使う旨へ更新する。
3. `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「スキル」表 (`close-reading`、`release`、`security-audit`、および `conformance-audit` の行) と「モデルの使い分け」の節を次のように改める。
   - 3 ファイル共通で `auditor`、`reader`、`runner` を順に `tier1`、`tier2`、`tier3` に改め、既定値以外の指定が無い限り `effort` は各モデルの既定値を使う旨を書く。また、`close-reading` の行の「使いかた」に「精読の標準は `tier2` とし、難易度が高いときは `tier1` に上げる。」、`release` の行の「使いかた」に「リリースノートは `tier2` が書く。」を足す。
   - `.claude/CLAUDE.md:136–137`、`:141`、および `:143` では、`tier1`、`tier2`、`tier3` のモデルを `Fable`、`Opus`、`Haiku` に改め (`Sonnet` の記述を外す)、136 行の「Sonnet (`reader`) に任せる」を「`tier2` (`Opus`) に任せる」、136–137 行の「Fable (`auditor`)」を「`tier1` (`Fable`)」、141 行の「Fable の調査や監査の結果」を「`tier1` の調査や監査の結果」に揃える。
   - `gemini/GEMINI.md:129` と `:136` の Antigravity の対応は、`tier1` が `Gemini 4 Neon`、`tier2` が `Gemini 4 Hydrogen`、`tier3` が `Gemini 4 Hydrogen` であり (`Hydrogen` を 2 回指定するのは意図的である旨を明記する)、`Gemini 4 Carbon` が必要なときは `Carbon` (`pro`) で実行するよう明示で指示する旨を書く。
4. `agents/skills/security-audit/SKILL.md` と `agents/skills/conformance-audit/SKILL.md` にある `auditor` の記述 (見出し `### auditor が変えなかったことの確かめ` を含む) をすべて `tier1` に改め、Antigravity で監査に `Carbon` が必要なときは明示で指示する旨を添える。あわせて、`agents/skills/release/SKILL.md` に「リリースノートは `tier2` が書く。」を足し、`agents/skills/close-reading/SKILL.md` (401–422 行) に精読の標準を `tier2` とし難易度が高いときは `tier1` に上げる旨を足す。
5. `docs/specifications.md` (272–277、296–298、317、319–320 行) と `docs/roadmap.md` (18–19 行) にある `auditor`、`reader`、`runner` を `tier1`、`tier2`、`tier3` に改め、`docs/specifications.md` に本 ADR へのリンク、Claude Code (`Fable`、`Opus`、`Haiku`) と Antigravity (`Gemini 4 Neon`、`Gemini 4 Hydrogen`、`Gemini 4 Hydrogen`、必要時の `Carbon` 明示指示)、既定の `effort`、およびデバイス定義と改名の旨を書く。
6. サブエージェントのファイル名、役割名、およびモデル対応を定めていた既存の ADR ([ADR 0111](0111-claude-agents-in-dotfiles.md)、[ADR 0117](0117-codex-model-roles.md)、[ADR 0126](0126-audit-skill.md)、[ADR 0143](0143-auditor-read-only-checks.md)、[ADR 0145](0145-terse-subagent-reports.md)、[ADR 0150](0150-gemini-cli-config.md)、[ADR 0151](0151-antigravity-config.md)、[ADR 0152](0152-antigravity-model-tiers.md)) の `Status:` 行に、本 ADR で更新した旨の修正記録を追記する。

## 実装しないこと

- 特定のモデル名 (バージョン番号等) や特定の CLI ツール、GUI 自動化ツール固有の起動構文を「原則」の本文にハードコードしない。モデル名やツール名は例示にとどめ、役割と特性で定義する。
- 各エージェントの許可ツールの一覧 (`tier1` と `tier3` に編集ツールを足さない点を含む) は変えない。
- 特権不足やアクセス権限不足の制限をエージェント側で技術的に迂回して突破することは許さず、`human-device` に委ねる。
- コミット済みの ADR 本文や既存の監査記録 (`docs/audits/`) の中にある `auditor`、`reader`、`runner` の表記は書き換えない。
- デバイス間のルーティング基準 (下位ティア優先、段階的エスカレーション、高価デバイスの非ブロッキング)、非同期の報告や質問の具体的な手順 (仮定の記録や問いのまとめ方)、並列実装の並行制御は、別の ADR で定める。

## 不変条件

なし。
共通指示とエージェント定義における役割の名称、境界、モデル割り当て、および説明の文言を定める ADR であり、プログラムの入力に対して成り立つ性質を書けないためである。

## 受けいれ条件

- A1: `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「原則」の節に「### デバイスの定義と使い分け」の小節があり、「実装すること」の 1 で定めた本文 (`effort` の既定値、`human-device` の特権とアクセス権限条件、全デバイスでの push やマージ、タグ作成、Issue と PR の公開投稿、および `tier2` によるリリースノート作成を含む) が三つのファイルで一字一句一致している。
- A2: `.claude/agents/`、`codex/agents/`、`gemini/agents/`、`antigravity/agents/` に `tier1`、`tier2`、`tier3` の合計 12 ファイルだけが存在し、Claude Code は `fable`、`opus`、`haiku`、Antigravity は 3 ファイルとも `flash` (`tier1` が `Neon`、`tier2` と `tier3` が `Hydrogen`)、Codex は `model_reasoning_effort = "medium"` に設定されている。
- A3: `.claude/`、`codex/`、`gemini/`、`antigravity/`、`agents/skills/`、`docs/specifications.md`、および `docs/roadmap.md` に、GitHub Actions の `${{ runner.temp }}` と過去 ADR のファイル名を除き、旧名 (`auditor`、`reader`、`runner`) が残っていない。`.claude/CLAUDE.md` のサブエージェント割り当てから `Sonnet` が除かれ、`agents/skills/release/SKILL.md`、`agents/skills/close-reading/SKILL.md`、および三つの共通指示の該当行に、`tier2` によるリリースノート作成と精読の標準 (`tier2`、高難度時は `tier1`) が書かれている。
- A4: `gemini/GEMINI.md` と `docs/specifications.md` に Antigravity の `Neon`、`Hydrogen`、`Hydrogen` の意図的な重複割り当てと、必要時の `Carbon` 明示指示が書かれ、対象 ADR の `Status:` 行が `adr-guard check-status` を通り、`adr-guard links` の検査が通る。

## テスト設計

- A1: 三つの共通指示ファイルから「### デバイスの定義と使い分け」の小節を抽出し、`diff` で完全に一致することを確かめる。
- A2: 4 つのエージェントディレクトリを一覧して 12 ファイルすべてが `tier1`、`tier2`、`tier3` であることを確認し、`.claude/agents/tier*.md` の `model`、`antigravity/agents/tier*.md` の `model`、および `codex/agents/tier*.toml` の `model_reasoning_effort` を `rg` で確かめる。
- A3: `rg --hidden -n '\b(auditor|reader|runner)\b' .claude/ codex/ gemini/ antigravity/ agents/skills/ docs/specifications.md docs/roadmap.md` を実行し、`${{ runner.temp }}` と過去 ADR ファイル名以外に一致が無いことを確かめる。
- A4: `adr-guard check-status`、`adr-guard links`、および `prh --rules ~/dotfiles/prh/prh.yml` を実行してすべて通ることを確かめる。

## トレードオフ

Claude Code の `tier2` を `Opus` とし、`tier1` のみ `Fable`、軽量実行の `tier3` を `Haiku` に分けることで、日常の標準設計や実装の品質を `Opus` で保ちつつ、最上位の `Fable` 予算を難題と監査に集中できる。
Antigravity では既定を `Gemini 4 Neon` (`tier1`) と `Gemini 4 Hydrogen` (`tier2` と `tier3` の双方) に抑え、必要な場面だけ明示で `Gemini 4 Carbon` を指示する運用とすることで、`Carbon` のクオータ消費を抑えられる。

一方で、Antigravity の `tier1` が自動で `Carbon` を使わなくなるため、厳密な監査や複雑な設計で `Carbon` の推論が要るときに明示指示を忘れると、品質が不足する恐れがある。
`gemini/GEMINI.md` と監査スキルに明示指示の条件を書いておくことで、呼び出し時の見落としを防ぐ。
また、特権やアクセス権限が得られない対象を `human-device` の用途へ明記することで、エージェントが権限外の操作を無理に突破しようとせず、安全に人間へ委ねられる。

## 参考文献

- [ADR 0111](0111-claude-agents-in-dotfiles.md): Claude Code のサブエージェントの定義を dotfiles で管理する
- [ADR 0117](0117-codex-model-roles.md): Codex でも、作業の種類ごとにモデルを使い分ける
- [ADR 0126](0126-audit-skill.md): セキュリティを監査する security-audit スキルと、ADR 違反と予算違反を監査する conformance-audit スキルを足す
- [ADR 0143](0143-auditor-read-only-checks.md): auditor がファイルを変えなかったことを、任せる側が監査の前後で確かめる
- [ADR 0145](0145-terse-subagent-reports.md): サブエージェントの報告と、指示者への報告を削る
- [ADR 0146](0146-requester-and-maintainer-terms.md): 指示の文の「本人」を、指示者とメンテナーに分ける
- [ADR 0150](0150-gemini-cli-config.md): Gemini CLI の設定を Claude Code と Codex に合わせて dotfiles で管理する
- [ADR 0151](0151-antigravity-config.md): Antigravity の設定を Claude Code と Codex に合わせて dotfiles で管理する
- [ADR 0152](0152-antigravity-model-tiers.md): Antigravity のモデルの大中小を Carbon、Neon、Hydrogen に定め、フックのステータス行編集を通す
