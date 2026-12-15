# ADR の採択と状態の遷移

採択されたら、まず `Status: proposed` のまま ADR をコミットし、次のコミットでステータスを `accepted` (実装済み) か `accepted-pending` (未実装) に変える。adr-guard は、追加の時点で `accepted` の ADR と、決まりにない状態の遷移を拒否する。
仕様を変更したくなった場合は、新たに修正用のADRを作成する。元のADRを書きかえてはいけない。
修正用の ADR が採択されたら、元の ADR のステータスを `superseded [{"part":null,"by":["docs/adr/NNNN-....md"]}]` にする。一部だけを変えたときは、`part` にその部分の名前 (節の名前など) を書く。`adr-guard trace` で修正の連なりをたどれる。
ADRを破棄する場合は、ステータスを `discarded` にして、理由をdocs/specifications.mdに記述する。

## ステータスと状態の遷移

ADR の状態は、ステータスの行 `Status: <値>` で表し、決まった遷移でだけ変えられる。
adr-guard の pre-commit hook と CI (`check-range`) は、コミットの前の状態からコミットの後の状態への遷移を検査し、決まりにない遷移を拒否する。
この検査は `--allow-status` と `ADR_GUARD_ALLOW` でも免除されない
([tett23/adr-guard ADR 0022](https://github.com/tett23/adr-guard/blob/v0.13.1/docs/adr/0022-status-transitions.md) の「コミット時の遷移検査」)。

値は次のとおりである。

| 値 | 意味 |
| --- | --- |
| `proposed` | 提案。レビューを待つ |
| `accepted` | 採択し、実装を終えた。[自動で確かめる条件](#自動で確かめる条件)は、[issue に記録する仕組み](#issue-に記録する仕組み)につないだ |
| `accepted-pending` | 採択し、実装を待つ |
| `superseded [<変更の配列>]` | 採択した後に、後の ADR が変更を記録した |
| `superseded-pending [<変更の配列>]` | 実装を待つ間に、後の ADR が変更を記録した |
| `rejected` | 却下した |
| `discarded` | 破棄した |
| `deprecated` | 採択した後に、使わなくなった |

許される遷移は次のとおりである。
新しい ADR は `proposed` でしか追加できず、採択や却下は後のコミットで記録する。
提案の時点の内容を Git の履歴に残すためである。

| 前 | 後 | 使う場面 |
| --- | --- | --- |
| (無い) | `proposed` | ADR を足す |
| `proposed` | `accepted`・`accepted-pending`・`rejected`・`discarded` | 採択、採択して実装を待つ、却下、破棄 |
| `accepted-pending` | `accepted` | 実装を終えた ([採択済みにする条件](#採択済みにする条件)を満たした) |
| `accepted-pending` | `superseded [...]`・`superseded-pending [...]` | 後の ADR が変更を記録した (実装を終えたか、まだか) |
| `superseded-pending [...]` | `superseded [...]` | 実装を終えた。変更の配列は前と同じにする |
| `accepted` | `superseded [...]` | 後の ADR が変更を記録した |
| `superseded [...]`・`superseded-pending [...]` | 同じ値で、変更の配列だけ違うもの | さらに後の ADR が変更を記録した |
| `accepted`・`accepted-pending`・`superseded [...]`・`superseded-pending [...]` | `deprecated` | 使わなくなった |

同じ状態を別の書き方に移すだけの変更 (旧形式の `ステータス: 採択` を `Status: accepted` にするなど) は、遷移として検査を通る。
`rejected`・`discarded`・`deprecated` からの遷移は無い。

変更の配列の要素は、`{"part":<部分の名前か null>,"by":[<修正先>],"kind":<種類>,"note":<注記>}` である。
`part` が `null` のときは ADR 全体を、文字列のときは節の名前などの一部を指す。
修正先は、リポジトリのルートからの相対パスか、`https://` で始まる URL である。
`kind` は `"replace"` (置換。省いたときの値)、`"supplement"` (補足)、`"note"` (注記) のどれかで、`note` は改行を含まない文字列である。
注記は修正先を持たず (`"by":[]`)、`note` を必ず持つ。補足や注記だけを記録するときも、`superseded` か `superseded-pending` を使う
([tett23/adr-guard ADR 0025](https://github.com/tett23/adr-guard/blob/v0.13.1/docs/adr/0025-extend-canonical-status-amendments.md))。
修正の連なりは `adr-guard trace`（および `adr-guard context <パス>`）でたどれる。

すべての状態トークンの後ろに半角空白 1 つを挟んで `{"depends":[...]}`（`superseded` と `superseded-pending` は `{"changes":[...],"depends":[...]}`、`"depends"` 省略可）を書ける。
`adr-guard check-status` は、ステータス行の数に加えて `changes` と `depends` の JSON 構文も検査する。
依存関係の参照先と実装順の確認には `adr-guard deps` を使う。

## 自動で確かめる条件

受けいれ条件のうち、人の手を介さずに CI のジョブで結果が決まるものを、「自動で確かめる条件」と呼ぶ (dotfiles の docs/adr/0166)。
次の三つの形がある。

1. 数の条件: 値を一つの数にでき、`<=` か `>=` で閾値と比べるもの。CI の時間の p95 や中央値、成果物の大きさ、定期のワークフローが続けて通った回数がそうである。
2. 成否の条件: CI のジョブが通るかで決まるもの。定期の fuzz、夜間のワークフロー、配布 CI の確認がそうである。
3. 比較の条件: ある変更の前と後を、ベンチマークで一度だけ比べるもの。比べる二つのコミットが決まっているので、繰り返し測っても結果は変わらない。

実機での操作、Acrobat や InDesign での確かめ、見た目の判断は、自動で確かめる条件ではない。
外部のリリースや、別の ADR の実装を待つ条件も、自動で確かめる条件ではない。
ただし、待つ先が自分のリポジトリの CI の実行であるもの (次のリリースの配布 CI など) は、成否の条件か数の条件である。

CI の構成を何組か並べて比べる条件は、比べる構成を動かすワークフローと、比べた値を一つの判定にするスクリプトを、そのリポジトリの ADR で決めたときに、比較の条件になる。
決めるまでは、自動で確かめる条件ではなく、その ADR は `accepted-pending` のまま待つ。

## 採択済みにする条件

`accepted-pending` と `superseded-pending [...]` の ADR は、次をすべて満たせば、自動で確かめる条件の結果を待たずに、`accepted` と `superseded [...]` に変える。

1. 実装すること (コード、テスト、文書) を終えている。
2. 自動で確かめる条件のほかの受けいれ条件を、すべて確かめている。
3. 自動で確かめる条件を、一つずつ、下の「issue に記録する仕組み」のどれかにつないでいる。つないでいるとは、その仕組みのワークフロー (予算を確かめるもの、報告のワークフロー、比較のワークフロー) が既定のブランチにあり、その条件を確かめる範囲に入っていることである。
4. ステータスを変える PR の本文に、自動で確かめる条件ごとに、つないだ仕組みと、今わかっている結果を並べている。結果は、記録が無ければ「未確認」、満たしていなければ「満たしていない」と記録の `file:line` を書く。

3 のために、コミットした ADR の受けいれ条件を予算の一覧に写すのは、新しく予算を決めることではない。
書き漏らした行を ADR に合わせて足すだけなので、その ADR を直す新しい ADR は要らない。
閾値は ADR に書いた値をそのまま使い、写した行はステータスを変える PR の本文に並べる。
ただし、計測や報告に新しいスクリプトやワークフローが要るときは、そのリポジトリの ADR で決めてから足す。

自動で確かめる条件でない受けいれ条件 (実機、Acrobat、InDesign、外部のリリースを待つもの) が残る ADR は、今のまま `accepted-pending` で待つ。

## issue に記録する仕組み

自動で確かめる条件は、三つの形ごとに次の仕組みで issue を立てる。
どのリポジトリでも、ラベルと題の形を同じにする。

| 形 | 仕組み | ラベル | 題 |
| --- | --- | --- | --- |
| 数の条件 | 予算の一覧の行にし、dotfiles の `bin/budget-check` で確かめる (`conformance-audit` スキルの「CI で予算を確かめる」) | `budget-violation` | `予算違反: <名前> (<一覧のパス>)` |
| 成否の条件 (ジョブの結論で決まるもの) | 定期のワークフローの完了ごとに動く報告のワークフローが、dotfiles の `bin/report-ci-failure --run <実行の番号> <fuzz\|scheduled>` で失敗したジョブを集める | `ci-failure` | `定期の fuzz の失敗: <ジョブの名前>` か `定期の CI の失敗: <ワークフローのファイル名>/<ジョブの名前>` |
| 成否の条件 (ジョブが通っても満たさないことがあるもの) | 見張るワークフローの中の報告のジョブが、確かめた結果のファイルで `bin/report-ci-failure release` か `fuzz` を動かす | `ci-failure` | `配布 CI の確認の失敗: <タグの名前>` か `定期の fuzz の失敗: <対象の名前>` |
| 比較の条件 | 比較のワークフローの報告のジョブが、比較が条件を満たさないときに `bin/report-ci-failure bench` を動かす | `ci-failure` | `ベンチマークの比較の失敗: ADR NNNN A<番号>` (モノレポでは `<module name> ADR NNNN A<番号>` か `root ADR NNNN A<番号>`) |

数の条件の予算は、既定のブランチの上で、人の手を介さずに繰り返し確かめる。
繰り返す仕組みは、`schedule` か、CI の完了ごとに動く `workflow_run` とする。
ベンチマークのように時間の掛かる計測を持つ予算は、`schedule` で確かめる。

成否の条件は、各リポジトリに報告のワークフローを一つ置いて確かめる。
報告のワークフローは、見張る定期のワークフローの名前を `on.workflow_run.workflows` に並べ、`types: [completed]` で動く。
動くのは、見張るワークフローの実行が、既定のブランチの上の `schedule` か `workflow_dispatch` の実行で、結論が `cancelled` でないときだけである。
実行全体が `cancelled` のときは、人が止めたので報告しない。
実行全体が `cancelled` でなく、その中のジョブが `cancelled` のとき (打ち切りなど) は、そのジョブを失敗に数える。
各リポジトリの ADR は、この起動の条件を、報告のワークフローの不変条件に書く。
見張られるワークフローには、書き込みの権限も報告の段も足さない。

比較の条件は、ステータスを変える PR をマージした後に、エージェントが比較のワークフローを `workflow_dispatch` で一度動かす。
比べる二つのコミットは、ADR の実装の前と後のコミットとし、ワークフローの入力で渡す。
エージェントは issue を手で立てず、報告のジョブに立てさせる。
手で立てると、題やラベルが仕組みの形とずれ、同じ条件に issue が二つできるためである。

`bin/report-ci-failure` を動かす報告のジョブは、計測やビルドのジョブと分ける。
報告のジョブは、`contents: read` と `issues: write` (実行の形では、加えて `actions: read`) の権限だけを持ち、リポジトリのビルド、テスト、計測を動かさない。
チェックアウトするのは、決めたコミットの dotfiles だけである。

記録した結果が、すでに条件を満たしていない ADR も、上の条件を満たせば `accepted` にし、満たしていないことは issue で追う。
数の条件は、PR をマージした後に、エージェントが予算を確かめるワークフローを `workflow_dispatch` で動かして、`bin/budget-check` に issue を立てさせる。

`bin/budget-check` と `bin/report-ci-failure` は issue を閉じない。
issue を閉じるのは、人かエージェントである。
閉じるには、実装を直して条件を満たすか、条件を変える新しい ADR を採択する。
条件を満たさないからといって、ステータスを `accepted-pending` に戻してはいけない (adr-guard はこの遷移を許さない)。
