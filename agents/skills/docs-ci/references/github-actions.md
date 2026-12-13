# GitHub Actions への組み込み方

変更判定ジョブを既存 workflow に足し、変更されたパスを NUL で区切って読む。改名は移動元と移動先を両方判定する。PR は merge-base と head の比較、既存ブランチへの push は before と after の比較を使う。差分を確定できない、差分が空、または対象外のイベントなら、ビルドが必要と判定する。

分類スクリプトを別ファイルに置く場合、PR はベースコミットから読み、PR 側でスクリプトを変更しても検査を省略できないようにする。導入 PR でベースにスクリプトがまだない場合は、ビルドとテストを実行する。workflow やスクリプトの変更自体もビルド・テストを省く対象から外す。

例では `scripts/ci-docs-only.sh` にスキルのスクリプトを写す。版は既存リポジトリの pin 方針に合わせる。

```yaml
jobs:
  changes:
    runs-on: ubuntu-latest
    permissions:
      contents: read
    outputs:
      docs_only: ${{ steps.classify.outputs.docs_only }}
    steps:
      - uses: actions/checkout@v7
        with:
          fetch-depth: 0
          persist-credentials: false
      - id: classify
        shell: bash
        env:
          BASE: ${{ github.event.pull_request.base.sha || github.event.before }}
          HEAD_SHA: ${{ github.event.pull_request.head.sha || github.sha }}
        run: |
          result=false
          if [[ "$GITHUB_EVENT_NAME" == pull_request ]]; then
            check="$RUNNER_TEMP/docs-only.sh"
            if [[ "$BASE" =~ ^[0-9a-f]{40}$ ]] &&
               git show "$BASE:scripts/ci-docs-only.sh" > "$check"; then
              result=$(bash "$check" "$GITHUB_EVENT_NAME" "$BASE" "$HEAD_SHA") || result=false
            fi
          else
            result=$(bash scripts/ci-docs-only.sh "$GITHUB_EVENT_NAME" "$BASE" "$HEAD_SHA") || result=false
          fi
          [[ "$result" == true ]] || result=false
          printf 'docs_only=%s\n' "$result" >> "$GITHUB_OUTPUT"
  test:
    needs: changes
    if: needs.changes.outputs.docs_only != 'true'
    # 既存の runs-on と steps を置く。
```

上の断片は検査ジョブを追加する例である。既存の `needs` と `if` があるときは、その依存と条件を残して変更判定を組み合わせる。例えば、テストジョブから成果物を受け取るビルドジョブは、テストがスキップされたときも起動するか確認する。文書・ADR・記録や予算チェックのジョブには、ビルドを行う条件を付けない。必須チェックの集約に `always()` がある場合は、意図したスキップを許し、必要なジョブの失敗や未実行を成功扱いしていないか確かめる。

`docs/budgets.md` は、独立した予算検査を確認してから除外対象に加える。README をコンパイルやドキュメント生成に埋め込む場合や、`docs/` にテスト入力がある場合は、先に例外として分類する。公開や配布に使うビルドは、文書の変更が成果物に影響する範囲を確認する。

| 変更 | ビルド・テスト | 文書・ADR と必要な予算の検査 |
| --- | --- | --- |
| 文書だけ | 省略 | 実行 |
| 文書とコード、設定、テスト入力の混在 | 実行 | 実行 |
| コードを文書に改名 | 実行 | 実行 |
| 差分取得不能、タグ、手動実行 | 既存のイベント条件に従って実行 | 既存のイベント条件に従って実行 |
