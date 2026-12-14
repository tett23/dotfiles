# ADR 0166: CI とベンチマークで確かめる受けいれ条件を待たずに採択し、満たさないときは issue を自動で立てる

Status: accepted-pending

## 文脈

Golem suite のリポジトリ (sofel、shem、emet、ktav、golem、aleph) には、実装を終えたのに `accepted-pending` のまま残る ADR がある。
残る受けいれ条件の多くは、CI の実行やベンチマークの結果である。
たとえば、夜間の fuzz が通ること、定期のワークフローが続けて通ること、CI の時間の p95、変更の前後のベンチマークの比較がそうである。
今は、エージェントが結果を待ち、記録を取り込んでから、ステータスを `accepted` に変えている。
そのため、結果を待つ間、ADR は実装待ちの一覧に残り続ける。

2026-12-14 に、メンテナーは次のように決めた。
CI やベンチマークで確かめる条件は待たずに、ADR を採択済み (`accepted`) にする。
条件を満たさなかったら、issue を自動で立てる。
実機と Acrobat で確かめる条件は、エージェントが自分で確かめる。

同じ日に、ktav では、この決定を ktav の中で実装する [tett23/ktav ADR 0068](https://github.com/tett23/ktav/blob/b7291c462fc0ff33f37f1adf91bf8407c784d40a/docs/adr/0068-accept-ci-checked-conditions-and-report-failures-in-issues.md) が採択された。
メンテナーは、同じことをリポジトリを横断して行い、issue のラベルと形をそろえると決めた。
この ADR は、横断の決まりと、各リポジトリが使う共通のスクリプトを決める。

## 調査した事項

### スキルの今の決まり

- `adr` スキルの「採択と状態の遷移」は、`accepted` を「採択し、実装を終えた」、`accepted-pending` を「採択し、実装を待つ」と定める (`agents/skills/adr/references/status.md` の 17〜26 行)。受けいれ条件をすべて確かめたかは、遷移の条件に書いていない。
- `conformance-audit` スキルは、`accepted` の ADR の自動で確かめる受けいれ条件について、番号を名前に持つテストがあり通るかを見る。予算違反は、予算の一覧と ADR の受けいれ条件の予算を、計測の記録か計測の手順で得た値と比べて見る (`agents/skills/conformance-audit/SKILL.md` の「観点」)。
- 予算の確かめを CI のどのイベントで動かすかは、各リポジトリの ADR で決める (グローバルの `CLAUDE.md` の「docs/ の構成」、[ADR 0129](0129-standard-docs-layout.md))。

### issue を立てる今の仕組み

- `bin/budget-check` は、予算の一覧 (`docs/budgets.md`) の各行の計測のコマンドを動かし、標準出力の最後の行の数を値として閾値と比べる。違反は、ラベル `budget-violation`、題 `予算違反: <名前> (<一覧のパス>)` の issue にまとめる。同じ題の開いた issue があれば、前の記録が無いとき、満たした後にまた違反したとき、前の違反より悪いときだけコメントを足し、満たしても issue は閉じない (`bin/budget-check` の 3〜15 行、210〜285 行。[ADR 0128](0128-budget-check-in-ci.md))。CI では、計測 (`--measure-to`) と書き込み (`--report-from`) を別のジョブに分ける ([ADR 0132](0132-budget-check-separate-measure-and-report.md))。
- [tett23/ktav ADR 0068](https://github.com/tett23/ktav/blob/b7291c462fc0ff33f37f1adf91bf8407c784d40a/docs/adr/0068-accept-ci-checked-conditions-and-report-failures-in-issues.md) は、ktav に `bin/report-ci-failure <release|fuzz> <名前> <失敗の項目のファイル>` を足す。ラベルは `ci-failure`、題は `配布 CI の確認の失敗: <名前>` と `定期の fuzz の失敗: <名前>` である。同じ題の開いた issue があれば、番号の最も小さいものにコメントし、無ければ作る。報告のジョブは `contents: read` と `issues: write` だけを持ち、ビルドや `cargo` を動かさない。

### 各リポジトリの残り (2026-12-14、各リポジトリの `origin/main`)

実装待ちの ADR の受けいれ条件を読み、残りを分けた。
「実装待ち」の数は、2026-12-14 の 22 時 (日本時間) ごろの`git grep -l '^Status: \(accepted\|superseded\)-pending' origin/main -- docs` の件数である。
「CI やベンチマークだけが残るもの」の列は、実装の有無を `git grep` の当たり外れで決めたので、推定を含む。
値の出どころは次のとおりである。
shem の 4,734 秒は `docs/audits/2026-12-13-ci-budget-conformance-audit.md` の 12 行、emet の 399 秒は emet の issue #46 の最新のコメント、golem の 486.5 秒は golem の `origin/main` (6a432b0b7) で `sh scripts/ci/ci-critical-path.sh` を動かした最後の行である。
sofel の件数は sofel の PR #571 の本文による。

| リポジトリ | 実装待ち | CI やベンチマークだけが残るもの | 今の issue の仕組み |
| --- | --- | --- | --- |
| sofel | 8 | なし。PR #571 が 13 件を `accepted` に、2 件を `superseded` にし、満たしていない条件を手で立てた issue #565〜#570 で追う。実装待ちの [sofel ADR 0226](https://github.com/tett23/sofel/blob/main/docs/adr/0226-report-unsorted-layout-script-tags-as-a-warning.md)、[0227](https://github.com/tett23/sofel/blob/main/docs/adr/0227-report-invalid-avar-segment-maps-as-a-warning.md)、[0229](https://github.com/tett23/sofel/blob/main/docs/adr/0229-skip-odd-cmap-segcountx2-in-differential-fuzz.md) の A3 (マージの後の定期の fuzz で決まった対象が通る) は、実装の後に成否の条件になる | 予算の一覧も `budget-check` も無い。`fuzz-scheduled.yml` (cron `23 3 * * 1,4`) は失敗を issue にしない |
| shem | 8 | [shem ADR 0056](https://github.com/tett23/shem/blob/main/docs/adr/0056-budget-ci-latency.md) (A1 の CI 時間の p95 が 300 秒以下。予算の一覧にあり、監査の記録で 4,734 秒) | `ci-budget.yml` が `workflow_run` で `budget-check` を動かす。`fuzz.yml` は issue に書かない |
| emet | 11 | [emet ADR 0057](https://github.com/tett23/emet/blob/main/docs/adr/0057-move-fuzz-to-nightly-ci.md) (A3 の CI 時間の p95 が 300 秒以下。予算の一覧に同じ指標の行 ([emet ADR 0030](https://github.com/tett23/emet/blob/main/docs/adr/0030-lsp-and-ci-performance-budgets.md) A2) があり、issue #46 の最新値 399 秒) | `budget-ci.yml` が `workflow_run` で `budget-check` を動かす。`fuzz-scheduled.yml` は失敗を issue にしない |
| ktav | 2 | [ktav ADR 0059](https://github.com/tett23/ktav/blob/main/docs/adr/0059-verify-release-budget-on-the-next-release.md) (次の新規リリースの配布 CI が通り、予算を満たす。[tett23/ktav ADR 0068](https://github.com/tett23/ktav/blob/b7291c462fc0ff33f37f1adf91bf8407c784d40a/docs/adr/0068-accept-ci-checked-conditions-and-report-failures-in-issues.md) で、成否の条件と数の条件につなぐ) | 配布 CI が `budget-check --report-from` を呼ぶ |
| golem | 66 | [golem root ADR 0536](https://github.com/tett23/golem/blob/main/docs/adr/0536-shorten-the-rest-b-ci-critical-path.md) (CI の critical path の中央値が 300 秒以下。予算の一覧にあり、486.5 秒)、[golem root ADR 0705](https://github.com/tett23/golem/blob/main/docs/adr/0705-lift-the-suite-stop-of-the-debug-rts-nightly.md) (マージの後の `debug-rts-nightly.yml` が通る)。[golem root ADR 0485](https://github.com/tett23/golem/blob/main/docs/adr/0485-run-the-pagination-proof-at-night.md) の A1 (夜間の実行 5 回の時間をロードマップに書く) は記録の作業で、自動で確かめる条件ではない | `budget-check` を CI で動かしていない。`enum.yml` だけが自前の予算の判定を定期に動かす |
| aleph | 66 | なし。実機での確かめだけが残るものが 26 件 | `assistant-bench.yml` が毎晩 `budget-check` を動かす |

[emet ADR 0060](https://github.com/tett23/emet/blob/main/docs/adr/0060-remove-redundant-host-builds-from-ci.md)、[0065](https://github.com/tett23/emet/blob/main/docs/adr/0065-shorten-pr-ci-critical-path-jobs.md)、[0066](https://github.com/tett23/emet/blob/main/docs/adr/0066-keep-the-musl-target-cache-and-save-it-only-on-main.md) と、[shem ADR 0100](https://github.com/tett23/shem/blob/main/docs/adr/0100-reduce-macos-ci-test-build-time.md) は、実装を終え、CI の構成を何組か並べて比べる条件が残る。
これらは、比べる構成を動かす仕組みも、比べた値を一つの判定にするスクリプトも無い。

## 実装すること

### 自動で確かめる条件

受けいれ条件のうち、人の手を介さずに CI のジョブで結果が決まるものを、「自動で確かめる条件」と呼ぶ。
次の三つの形がある。

1. 数の条件: 値を一つの数にでき、`<=` か `>=` で閾値と比べるもの。CI の時間の p95 や中央値、成果物の大きさ、定期のワークフローが続けて通った回数がそうである。
2. 成否の条件: CI のジョブが通るかで決まるもの。定期の fuzz、夜間のワークフロー、配布 CI の確認がそうである。
3. 比較の条件: ある変更の前と後を、ベンチマークで一度だけ比べるもの。比べる二つのコミットが決まっているので、繰り返し測っても結果は変わらない。

実機での操作、Acrobat や InDesign での確かめ、見た目の判断は、自動で確かめる条件ではない。
外部のリリースや、別の ADR の実装を待つ条件も、自動で確かめる条件ではない。
ただし、待つ先が自分のリポジトリの CI の実行であるもの (次のリリースの配布 CI など) は、成否の条件か数の条件である。

CI の構成を何組か並べて比べる条件 (CI の時間を、今の構成と候補の構成で比べるもの) は、比べる構成を動かすワークフローと、比べた値を一つの判定にするスクリプトを、そのリポジトリの ADR で決めたときに、比較の条件になる。
決めるまでは、自動で確かめる条件ではなく、その ADR は `accepted-pending` のまま待つ。

### 採択済みにする条件

`accepted-pending` と `superseded-pending [...]` の ADR は、次をすべて満たせば、自動で確かめる条件の結果を待たずに、`accepted` と `superseded [...]` に変える。

1. 実装すること (コード、テスト、文書) を終えている。
2. 自動で確かめる条件のほかの受けいれ条件を、すべて確かめている。
3. 自動で確かめる条件を、一つずつ、下の「issue に記録する仕組み」のどれかにつないでいる。つないでいるとは、その仕組みのワークフロー (予算を確かめるもの、報告のワークフロー、比較のワークフロー) が既定のブランチにあり、その条件を確かめる範囲に入っていることである。
4. ステータスを変える PR の本文に、自動で確かめる条件ごとに、つないだ仕組みと、今わかっている結果 (記録が無ければ「未確認」、満たしていなければ「満たしていない」と記録の `file:line`) を並べている。

3 のために、すでにコミットした ADR の受けいれ条件を予算の一覧に写すことは、新しく予算を決めることではない。
`conformance-audit` スキルは、ADR の受けいれ条件に予算を書いたら、同じ変更で予算の一覧にも書くと決めている。
写すのは、そのときに書き漏らした行を、ADR に合わせて足すことである。
予算の一覧と ADR が食い違うときは ADR が正で、一覧を ADR に合わせる (グローバルの `CLAUDE.md` の「docs/ の構成」)。
そのため、写すために、その ADR を直す新しい ADR は要らない。
閾値は、ADR に書いた値をそのまま使う。
写した行は、ステータスを変える PR の本文に並べる。
ただし、計測や報告に新しいスクリプトやワークフローが要るときは、そのリポジトリの ADR で決めてから足す。

### issue に記録する仕組み

三つの形ごとに、次の仕組みで issue を立てる。
どのリポジトリでも、ラベルと題の形を同じにする。

| 形 | 仕組み | ラベル | 題 |
| --- | --- | --- | --- |
| 数の条件 | 予算の一覧の行にし、`bin/budget-check` で確かめる ([ADR 0128](0128-budget-check-in-ci.md)、[ADR 0132](0132-budget-check-separate-measure-and-report.md)) | `budget-violation` | `予算違反: <名前> (<一覧のパス>)` |
| 成否の条件 (ジョブの結論で決まるもの) | 定期のワークフローの完了ごとに動く報告のワークフローが、`bin/report-ci-failure --run` で失敗したジョブを集める | `ci-failure` | 下の「題の形」 |
| 成否の条件 (ジョブが通っても満たさないことがあるもの。配布 CI のキャッシュの復元など) | 見張るワークフローの中の報告のジョブが、確かめた結果のファイルで `bin/report-ci-failure release` か `fuzz` を動かす | `ci-failure` | 下の「題の形」 |
| 比較の条件 | 比較のワークフローの報告のジョブが、比較が条件を満たさないときに `bin/report-ci-failure bench` を動かす | `ci-failure` | 下の「題の形」 |

数の条件の予算は、既定のブランチの上で、人の手を介さずに繰り返し確かめる。
繰り返す仕組みは、`schedule` か、CI (既定のブランチか PR の CI) の完了ごとに動く `workflow_run` とする。
ベンチマークのように時間の掛かる計測を持つ予算は、`schedule` で確かめる。

成否の条件は、各リポジトリに報告のワークフローを一つ置いて確かめる。
報告のワークフローは、見張る定期のワークフローの名前を `on.workflow_run.workflows` に並べ、`types: [completed]` で動く。
動くのは、見張るワークフローの実行が、既定のブランチの上の `schedule` か `workflow_dispatch` の実行で、結論が `cancelled` でないときだけである。
実行全体が `cancelled` のときは、人が止めたので報告しない。
実行全体が `cancelled` でなく、その中のジョブが `cancelled` のとき (打ち切りなど) は、そのジョブを失敗に数える。
各リポジトリの ADR は、この起動の条件を、報告のワークフローの不変条件に書く。
報告のワークフローは、その実行の番号を `bin/report-ci-failure --run` に渡し、失敗したジョブごとに issue を立てさせる。
一つの報告のワークフローがリポジトリのすべての定期のワークフローを見張るので、見張られるワークフローには、書き込みの権限も報告の段も足さない。

比較の条件は、ステータスを変える PR をマージした後に、エージェントが比較のワークフローを `workflow_dispatch` で一度動かす。
比べる二つのコミットは、ADR の実装の前と後のコミットとし、ワークフローの入力で渡す。
比較の結果がすでに記録にあり、条件を満たしていないときも、同じく動かす。
エージェントは issue を手で立てず、報告のジョブに立てさせる。
手で立てると、題やラベルが仕組みの形とずれ、同じ条件に issue が二つできるためである。

### 共通のスクリプト `bin/report-ci-failure`

dotfiles に `bin/report-ci-failure` を足す。
各リポジトリの CI は、`bin/budget-check` と同じく、dotfiles を決めたコミットに固定してチェックアウトし、このスクリプトを動かす。
使いかたは次の二つである。

```
bin/report-ci-failure <release|fuzz|scheduled|bench> <名前> <失敗の項目のファイル>
bin/report-ci-failure --run <実行の番号> <fuzz|scheduled>
```

一つ目 (ファイルの形) は、[tett23/ktav ADR 0068](https://github.com/tett23/ktav/blob/b7291c462fc0ff33f37f1adf91bf8407c784d40a/docs/adr/0068-accept-ci-checked-conditions-and-report-failures-in-issues.md) の「Issue を立てるスクリプト」と同じ振る舞いで、種類を二つ足したものである。
二つ目 (実行の形) は、終わった Actions の実行から失敗したジョブを読み、ジョブごとに一つ目と同じ手順で issue を立てる。
最初の引数が `--run` のときは実行の形、そのほかはファイルの形として読む。

#### 題の形

| 種類 | 名前 | 題 |
| --- | --- | --- |
| `release` | タグの名前 | `配布 CI の確認の失敗: <名前>` |
| `fuzz` | ファイルの形では fuzz の対象の名前。実行の形ではジョブの名前 (`fuzz (subset)` など) | `定期の fuzz の失敗: <名前>` |
| `scheduled` | `<ワークフローのファイル名>/<ジョブの名前>` (`debug-rts-nightly.yml/suites (ubuntu-24.04)` など) | `定期の CI の失敗: <名前>` |
| `bench` | `ADR NNNN A<番号>` (モノレポでは `<module name> ADR NNNN A<番号>` か `root ADR NNNN A<番号>`) | `ベンチマークの比較の失敗: <名前>` |

`release` と `fuzz` の題の形は、[tett23/ktav ADR 0068](https://github.com/tett23/ktav/blob/b7291c462fc0ff33f37f1adf91bf8407c784d40a/docs/adr/0068-accept-ci-checked-conditions-and-report-failures-in-issues.md) と同じである。
ktav の名前は fuzz の対象の名前だけで、ほかのリポジトリの実行の形の名前はジョブの名前なので、同じ対象でも題は違う。
issue はリポジトリごとに立つので、この違いで issue が重なることはない。

#### ファイルの形の振る舞い

失敗の項目のファイルは、空白でない文字を含む一行を一つの項目として読み、空行と空白だけの行を読み飛ばす。
本文は、失敗の項目の箇条書き、コミットの SHA (`GITHUB_SHA`)、Actions の実行の URL (`$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID`) を含む。

スクリプトは、`gh` を次の順で呼ぶ。

1. `gh label create ci-failure --color B60205 --description <説明> --force` で、ラベルを作るか、既にあれば上書きする。
2. `gh issue list --state open --label ci-failure --search "<題> in:title" --json number,title` で、開いた issue を探す。
3. 返った issue のうち、題が完全に一致するものがあれば、番号の最も小さいものに `gh issue comment <番号> --body <本文>` でコメントする。無ければ、`gh issue create --title <題> --label ci-failure --body <本文>` で作る。

失敗の項目が無いときは、`gh` を呼ばずに終了コード 0 で終わる。
`--help` を一つだけ渡したときは、ヘルプを標準出力に書き、終了コード 0 で終わる。
ファイルの形で、種類が四つのどれでもないとき、引数が三つでないとき (`--help` だけのときを除く)、失敗の項目のファイルを読めないとき、四つの環境変数のどれかが空のときは、`gh` を呼ばずに 0 でない終了コードで終わる。
`gh` が失敗したときは、その時点で 0 でない終了コードで終わる。

#### 実行の形の振る舞い

実行の形は、次の順で動く。

1. `gh api repos/{owner}/{repo}/actions/runs/<実行の番号>` で、実行のワークフローのパス (`path`。題の `<ワークフローのファイル名>` は、その最後の `/` より後)、コミット (`head_sha`)、URL (`html_url`) を読む。
2. `gh api "repos/{owner}/{repo}/actions/runs/<実行の番号>/jobs?per_page=100" --paginate --slurp` で、すべてのジョブを読む。
3. 結論 (`conclusion`) が `success`、`skipped`、`neutral` のどれでもないジョブを、失敗したジョブとする。
4. 失敗したジョブごとに、上の「題の形」で名前を決め、項目が一つ (`<ジョブの名前>: <結論> (<ジョブの URL>)`) のファイルの形と同じ手順で、ラベルを用意し、issue を探し、作るかコメントする。本文のコミットと実行の URL は、環境変数ではなく、1 で読んだ見張られた実行のものを使う。

失敗したジョブが無いときは、issue を探さずに終了コード 0 で終わる。
`--run` の後の引数が二つでないとき、種類が `fuzz` と `scheduled` のどちらでもないとき、実行の番号が正の整数でないとき、環境変数 `GH_REPO` が空のときは、`gh` を呼ばずに 0 でない終了コードで終わる。
`gh` が失敗したときは、その時点で 0 でない終了コードで終わる。

スクリプトは POSIX の `sh`、`gh`、`jq` で書き、`shellcheck` の対象 (`.github/workflows/ci.yml` の 29〜33 行) に足す。

#### 報告のジョブの形

`bin/report-ci-failure` を動かすジョブは、[ADR 0132](0132-budget-check-separate-measure-and-report.md) と同じく、計測やビルドのジョブと分ける。
報告のジョブは、`contents: read` と `issues: write` (実行の形では、加えて `actions: read`) の権限だけを持ち、リポジトリのビルド、テスト、計測を動かさない。
チェックアウトするのは、決めたコミットの dotfiles だけである。
ファイルの形で使うときは、見張るジョブの結果を `if: ${{ !cancelled() }}` の段でアーティファクトに失敗の項目ごとに一行で残し、報告のジョブがそれを読む。
打ち切りで結果を残せなかったジョブは、アーティファクトが無いので失敗に数える。

### すでに満たしていない条件と、手で立てた issue

記録した結果が、すでに条件を満たしていない ADR もある。
この場合も、上の条件を満たせば ADR を `accepted` にし、満たしていないことは issue で追う。
数の条件は、PR をマージした後に、エージェントが予算を確かめるワークフローを `workflow_dispatch` で動かして、`bin/budget-check` に issue を立てさせる。
比較の条件は、上の「issue に記録する仕組み」のとおり、比較のワークフローを動かす。

この ADR より前に、手で立てた issue で条件を追っているリポジトリもある (sofel の #565〜#570)。
そのリポジトリは、仕組みを入れた後、仕組みが立てた issue へのリンクを手で立てた issue に書いて、手で立てた issue を閉じる。
この ADR より前に `accepted` にした ADR のうち、どの仕組みにもつなげない条件 (判定の式が記録の列で決まらない比較など) が残るものは、手で立てた issue のまま追う。
adr-guard は `accepted` から `accepted-pending` への遷移を許さないので、ステータスは戻さない。
つなぐ仕組みをそのリポジトリの ADR で決めたら、手で立てた issue を仕組みの issue に移す。

issue を閉じるのは、人かエージェントである。
`bin/budget-check` と `bin/report-ci-failure` は、issue を閉じない。
閉じるには、実装を直して条件を満たすか、条件を変える新しい ADR を採択する。
条件を変える ADR は、元の ADR を `superseded [...]` にする。

### スキルと CLAUDE.md

- `adr` スキルの「採択と状態の遷移」に、上の「自動で確かめる条件」「採択済みにする条件」「issue に記録する仕組み」を書く。`accepted` の意味は「採択し、実装を終えた。自動で確かめる条件は、issue に記録する仕組みにつないだ」とする。
- `conformance-audit` スキルの「ADR 違反」の観点に、自動で確かめる条件が issue に記録する仕組みにつながっていない `accepted` の ADR を、違反に数えることを書く。満たしていない自動で確かめる条件は、ADR 違反ではなく、予算違反か開いた `ci-failure` の issue として返す。
- `.claude/CLAUDE.md` (グローバルの `CLAUDE.md`) の「ADR」の節に、この決まりを一文で書く。`codex/AGENTS.md` と `gemini/GEMINI.md` も同じく変える ([ADR 0114](0114-codex-agents-md.md))。

## 実装しないこと

- `bin/budget-check` は変えない。
- 各リポジトリのワークフローは、この ADR では足さない。各リポジトリの ADR で足す。
- ktav の `bin/report-ci-failure` を dotfiles のものに置き換えることは、この ADR では決めない。題とラベルが同じなので、置き換えなくても issue はそろう。
- 自動で確かめる条件でない受けいれ条件 (実機、Acrobat、InDesign、外部のリリースを待つもの) は、この決まりの外に置き、今のまま `accepted-pending` で待つ。
- 実機と Acrobat の確かめをエージェントがどう行うか (使う機械、操作の範囲) は、この ADR では決めない。
- issue を自動で閉じること。GitHub Issues のほかの宛先への通知。

## CLI の呼び出しとヘルプ

```
bin/report-ci-failure <release|fuzz|scheduled|bench> <名前> <失敗の項目のファイル>
bin/report-ci-failure --run <実行の番号> <fuzz|scheduled>
```

```
$ bin/report-ci-failure --help
Usage: bin/report-ci-failure <release|fuzz|scheduled|bench> <name> <failures-file>
       bin/report-ci-failure --run <run-id> <fuzz|scheduled>

Open or update a ci-failure issue for a failed release check, scheduled fuzz run,
scheduled workflow job, or one-off benchmark comparison.
Each line of <failures-file> with a non-blank character is one failed check.
A file without such lines does nothing.
An open ci-failure issue with the same title gets a comment instead of a new issue.
Requires GITHUB_SHA, GITHUB_SERVER_URL, GITHUB_REPOSITORY and GITHUB_RUN_ID.

With --run, read the jobs of a finished Actions run of GH_REPO and open or
update one ci-failure issue for each job whose conclusion is not success,
skipped or neutral. The issue body names the commit and the URL of that run.
```

```
$ GH_REPO=<owner>/<repo> bin/report-ci-failure --run <実行の番号> scheduled
定期の CI の失敗: <ファイル名>/<ジョブの名前>: created #<番号>
```

二つ目の例の出力の行の形 (題と、作ったかコメントしたかと番号) は、実装で決める。

## 不変条件

- I1: 失敗の項目が無いとき、`bin/report-ci-failure` は `gh` を一度も呼ばず、終了コード 0 で終わる。
- I2: 失敗の項目が一つ以上あり、`gh issue list` が題の完全に一致する issue を返さないとき、`gh label create` を一度、`gh issue create` を一度だけ呼び、その本文はすべての項目、コミットの SHA、実行の URL を含む。
- I3: 失敗の項目が一つ以上あり、`gh issue list` が題の完全に一致する issue を一つ以上返すとき、`gh issue create` を呼ばず、番号の最も小さい issue に、I2 と同じ本文で `gh issue comment` を一度だけ呼ぶ。
- I4: ファイルの形で、種類が `release`、`fuzz`、`scheduled`、`bench` のどれでもないとき、引数が三つでないとき (`--help` だけのときを除く)、失敗の項目のファイルを読めないとき、四つの環境変数のどれかが空のとき、`gh` を呼ばずに 0 でない終了コードで終わる。
- I5: ファイルの形と実行の形のどちらでも、`gh` のどれかの呼び出しが失敗したとき、後の `gh` を呼ばずに 0 でない終了コードで終わる。実行の形で、前のジョブの issue を書いた後に失敗したときも、後のジョブの issue は書かない。
- I6: 種類と名前から決まる題は、「題の形」の表のとおりである。実行の形の `scheduled` の名前は、`path` の最後の `/` より後とジョブの名前を `/` でつないだものである。
- I7: 実行の形で、結論が `success`、`skipped`、`neutral` のどれでもないジョブの数を n とすると、`gh issue create` と `gh issue comment` の呼び出しの和はちょうど n である。名前が同じジョブが二つ失敗したときは、二つ目は一つ目の issue へのコメントになる。
- I8: 実行の形の本文は、見張られた実行の `head_sha` と `html_url` を含み、環境変数の `GITHUB_SHA` と `GITHUB_RUN_ID` を使わない。
- I9: 実行の形で、`--run` の後の引数が二つでないとき、種類が `fuzz` と `scheduled` のどちらでもないとき、実行の番号が正の整数でないとき、`GH_REPO` が空のとき、`gh` を呼ばずに 0 でない終了コードで終わる。

| 入力 | 期待 | 不変条件 |
| --- | --- | --- |
| 空のファイル | `gh` を呼ばない、終了コード 0 | I1 |
| 空行と空白だけの行のファイル | `gh` を呼ばない、終了コード 0 | I1 |
| 項目が一つ、一致する issue なし | issue を一つ作る | I2 |
| 項目が三つ、一致する issue なし | 三つの項目を本文に持つ issue を一つ作る | I2 |
| 項目が一つ、題が前方一致だけの issue が一つ | issue を一つ作る | I2 |
| 項目が一つ、一致する issue が一つ | その issue にコメントを一つ足す | I3 |
| 項目が一つ、一致する issue が二つ (3 番と 7 番) | 3 番にコメントを一つ足す | I3 |
| `--help` だけ | ヘルプを書く、`gh` を呼ばない、終了コード 0 | I4 |
| 種類が `nightly` | `gh` を呼ばない、0 でない終了コード | I4 |
| 引数が二つ | `gh` を呼ばない、0 でない終了コード | I4 |
| ファイルが無い | `gh` を呼ばない、0 でない終了コード | I4 |
| `GITHUB_RUN_ID` が空 | `gh` を呼ばない、0 でない終了コード | I4 |
| `gh issue list` が失敗 | `issue create` と `issue comment` を呼ばない、0 でない終了コード | I5 |
| 四つの種類のそれぞれ、名前 `x` | 題が表のとおり | I6 |
| 実行の形、ジョブがすべて `success` か `skipped` | issue を探さない、終了コード 0 | I7 |
| 実行の形、`failure` が一つ、`cancelled` が一つ、`success` が一つ | issue の作成かコメントが二つ、題が二つとも違う | I7 |
| 実行の形、名前が同じ `failure` が二つ | issue を一つ作り、それに一つコメントする | I7 |
| 実行の形、`path` が `.github/workflows/x.yml`、ジョブ `j` が `failure`、種類 `scheduled` | 題が `定期の CI の失敗: x.yml/j` | I6 |
| 実行の形、`failure` が二つで、一つ目の `issue create` が失敗 | 二つ目の issue を書かない、0 でない終了コード | I5 |
| `--run 1` だけ (種類が無い) | `gh` を呼ばない、0 でない終了コード | I9 |
| 実行の形、ジョブが 101 個で、二ページ目の一つだけ `failure` | issue の作成かコメントが一つ | I7 |
| 実行の形、`failure` が一つ | 本文に実行の `head_sha` と `html_url` がある | I8 |
| 実行の形、種類が `release` | `gh` を呼ばない、0 でない終了コード | I9 |
| 実行の形、実行の番号が `abc` | `gh` を呼ばない、0 でない終了コード | I9 |
| 実行の形、`GH_REPO` が空 | `gh` を呼ばない、0 でない終了コード | I9 |

## 受けいれ条件

- A1: I1〜I9 のテストが、dotfiles の CI の `zsh-tests` のジョブで通る。
- A2: `agents/skills/adr/references/status.md` に「自動で確かめる条件」の定義、`accepted` の意味の書き換え、「採択済みにする条件」、「issue に記録する仕組み」が、`agents/skills/conformance-audit/SKILL.md` に上の観点が書いてある。
- A3: `.claude/CLAUDE.md` (グローバルの `CLAUDE.md`)、`codex/AGENTS.md`、`gemini/GEMINI.md` の「ADR」の節に、同じ一文がある。

## テスト設計

- I1〜I9: `zsh/tests/report-ci-failure.test.zsh` で、`PATH` の先頭に偽の `gh` を置いて `bin/report-ci-failure` を動かす。偽の `gh` は、`zsh/tests/budget-check.test.zsh` と同じく、呼ばれた引数を記録し、`issue list` と `api` には境界の表の行ごとに用意した JSON を返す。テストは、記録した呼び出しの回数と引数、終了コード、本文と題の中身を確かめる。テストの名前は `ADR 0166 I1: ...` の形にする。
- A1: 上のテストを、`zsh-tests` のジョブが `zsh/tests/*.test.zsh` として動かす。
- A2・A3: 実装の PR で `rg -n '自動で確かめる条件' agents/skills/adr agents/skills/conformance-audit .claude/CLAUDE.md codex/AGENTS.md gemini/GEMINI.md` を動かし、各ファイルに該当の行があることを確かめる。

## トレードオフ

- `accepted` の ADR でも、自動で確かめる条件を満たしていないことがある。そのことは ADR を読んでもわからず、`budget-violation` と `ci-failure` の issue を見ないとわからない。代わりに、実装を終えた ADR が実装待ちの一覧から消え、結果を待って記録を取り込む手間がなくなる。
- 新しい状態 (`accepted-measuring` など) を足す案もあった。adr-guard の状態の遷移 ([tett23/adr-guard ADR 0022](https://github.com/tett23/adr-guard/blob/v0.13.1/docs/adr/0022-status-transitions.md)) を変える必要があり、全リポジトリの adr-guard を上げる手間がかかるので、とらない。
- 条件を満たさなかったときに、ステータスを `accepted-pending` に戻す案もあった。adr-guard は `accepted` から `accepted-pending` への遷移を許さない。また、結果のぶれで状態が行き来するので、とらない。
- 比較の条件を、数の条件と同じく予算の一覧に入れる案もあった。比べる二つのコミットが決まっているので、繰り返し測っても結果は変わらず、定期に動かすと CI の時間を無駄にする。そのため、一度だけ動かして、成否で issue を立てる。
- 成否の条件を、見張られるワークフローごとに報告のジョブを足して確かめる案もあった ([tett23/ktav ADR 0068](https://github.com/tett23/ktav/blob/b7291c462fc0ff33f37f1adf91bf8407c784d40a/docs/adr/0068-accept-ci-checked-conditions-and-report-failures-in-issues.md) の形)。定期のワークフローが多いリポジトリ (golem は 11) では、どのワークフローにも書き込みの権限と報告の段を足すことになる。一つの報告のワークフローが `workflow_run` で見張る形なら、書き込みの権限は一か所に留まり、見張るワークフローを足すときも名前を一つ足すだけで済む。ただし、ジョブの中の細かい確かめ (ktav の配布 CI のキャッシュの復元のように、ジョブが通っても満たさないもの) は、ジョブの結論に出ないので、その確かめはファイルの形で報告する。
- `bin/report-ci-failure` を各リポジトリに写す案もあった。題とラベルを全リポジトリでそろえるには、一か所に置くほうが食い違いにくい。`bin/budget-check` と同じく、dotfiles に置く。

## 参考文献

- [tett23/ktav ADR 0068](https://github.com/tett23/ktav/blob/b7291c462fc0ff33f37f1adf91bf8407c784d40a/docs/adr/0068-accept-ci-checked-conditions-and-report-failures-in-issues.md)
- [ADR 0128](0128-budget-check-in-ci.md)
- [ADR 0132](0132-budget-check-separate-measure-and-report.md)
