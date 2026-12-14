#!/usr/bin/env zsh
# bin/report-ci-failure のテスト (docs/adr/0166)。使い方: zsh zsh/tests/report-ci-failure.test.zsh
# gh は PATH の先頭に置いた偽の gh で置き換え、issue とコメントとラベルの状態をファイルに記録する。
# jq の無い環境では飛ばす
emulate -L zsh
setopt no_unset

local root=${0:A:h:h:h}
local rcf=$root/bin/report-ci-failure
if (( ! $+commands[jq] )); then
  print "SKIP jq がありません"
  exit 0
fi

local work=$(mktemp -d "${TMPDIR:-/tmp}/report-ci-failure-test.XXXXXX")
trap "command rm -rf -- ${(q)work}" EXIT

# 偽の gh。状態は $FAKE_GH_STATE の下に置く:
#   issues.json   [{number,title,body,labels:[名前],state}]
#   comments/<番号>.json  [{body}]
#   run.json      gh api .../actions/runs/<番号> が返すもの
#   jobs.json     実行のジョブの平らな配列。per_page ごとのページに分けて返す
#   calls.log     呼ばれた引数を一行ずつ
#   FAKE_GH_FAIL  この部分文字列を引数に含む呼び出しを失敗させる
mkdir -p $work/bin
cat > $work/bin/gh <<'EOF'
#!/usr/bin/env zsh
emulate -L zsh
st=$FAKE_GH_STATE
print -r -- "$*" >> $st/calls.log
if [[ -n ${FAKE_GH_FAIL:-} && "$*" == *${FAKE_GH_FAIL}* ]]; then print -u2 "fake gh: fail"; exit 1; fi
case "$1 $2" in
  ("label create") print -r -- "$3" >> $st/labels; exit 0 ;;
  ("issue list")
    local label= state= search=
    shift 2
    while (( $# )); do
      case $1 in
        (--label) label=$2; shift 2 ;;
        (--state) state=$2; shift 2 ;;
        (--search) search=$2; shift 2 ;;
        (*) shift ;;
      esac
    done
    # GitHub の検索のように、題が検索の語を含むものを返す (完全な一致に絞らない)
    search=${search% in:title}
    jq -c --arg l "$label" --arg s "$state" --arg q "$search" \
      '[.[] | select(.state == $s and (.labels | index($l)) and (.title | contains($q)))] | sort_by(-.number) | map({number,title})' $st/issues.json
    exit 0 ;;
  ("issue create")
    local title= body= label=
    shift 2
    while (( $# )); do
      case $1 in
        (--title) title=$2; shift 2 ;;
        (--body) body=$2; shift 2 ;;
        (--label) label=$2; shift 2 ;;
        (*) shift ;;
      esac
    done
    local n=$(( $(jq 'map(.number) | max // 0' $st/issues.json) + 1 ))
    jq -c --argjson n $n --arg t "$title" --arg b "$body" --arg l "$label" \
      '. + [{number:$n, title:$t, body:$b, labels:[$l], state:"open"}]' $st/issues.json > $st/tmp && mv $st/tmp $st/issues.json
    print "https://example.invalid/o/r/issues/$n"; exit 0 ;;
  ("issue comment")
    local n=$3 body=
    shift 3
    while (( $# )); do
      case $1 in (--body) body=$2; shift 2 ;; (*) shift ;; esac
    done
    [[ -f $st/comments/$n.json ]] || print '[]' > $st/comments/$n.json
    jq -c --arg b "$body" '. + [{body:$b}]' $st/comments/$n.json > $st/tmp && mv $st/tmp $st/comments/$n.json
    print "https://example.invalid/o/r/issues/$n#issuecomment-1"; exit 0 ;;
esac
if [[ $1 == api ]]; then
  local a apipath=
  for a in "$@"; do [[ $a == repos/* ]] && apipath=$a; done
  case $apipath in
    (repos/\{owner\}/\{repo\}/actions/runs/<->) cat $st/run.json; exit 0 ;;
    (repos/\{owner\}/\{repo\}/actions/runs/<->/jobs\?per_page=100)
      # 100 件ずつのページに分ける。--paginate が無ければ最初のページだけ、--slurp ならページの配列で返す
      local pages=$(jq -c '[range(0; (length / 100 | ceil) | if . == 0 then 1 else . end) as $i | {total_count: length, jobs: .[$i*100:($i+1)*100]}]' $st/jobs.json)
      if [[ "$*" != *--paginate* ]]; then print -r -- "$pages" | jq -c '.[0]'
      elif [[ "$*" == *--slurp* ]]; then print -r -- "$pages"
      else print -r -- "$pages" | jq -c '.[]'
      fi
      exit 0 ;;
  esac
fi
print -u2 "fake gh: unknown: $*"; exit 2
EOF
chmod +x $work/bin/gh

local -i failures=0
check() {
  if [[ $2 == $3 ]]; then print -r -- "PASS $1"; else print -r -- "FAIL $1 expected=${(q+)3} actual=${(q+)2}"; (( failures++ )); fi
}

local st
setup() {
  st=$(mktemp -d $work/state.XXXXXX)
  mkdir -p $st/comments
  print '[]' > $st/issues.json
  print '[]' > $st/jobs.json
  print '{"path":".github/workflows/x.yml","head_sha":"runsha999","html_url":"https://example.invalid/o/r/actions/runs/42"}' > $st/run.json
  : > $st/calls.log
}
# 失敗の項目のファイルを作り、パスを出す
items() { print -rl -- "$@" > $st/items; print -r -- $st/items }
# report-ci-failure を動かし、終了コードを $code、標準出力を $out に入れる。環境変数は ENV_* で上書きできる
local code out
local ENV_SHA=abc1234 ENV_SERVER=https://example.invalid ENV_REPO=o/r ENV_RUN_ID=1 ENV_GH_REPO=o/r
run_rcf() {
  out=$(PATH=$work/bin:$PATH FAKE_GH_STATE=$st FAKE_GH_FAIL=${FAKE_GH_FAIL:-} GITHUB_SHA=$ENV_SHA GITHUB_SERVER_URL=$ENV_SERVER \
    GITHUB_REPOSITORY=$ENV_REPO GITHUB_RUN_ID=$ENV_RUN_ID GH_REPO=$ENV_GH_REPO sh $rcf "$@" 2>$st/err); code=$?
}
ncalls() { wc -l < $st/calls.log | tr -d ' ' }
calls() { grep -c -- "$1" $st/calls.log }
issues() { jq -r --arg t "$1" '[.[] | select(.title == $t)] | length' $st/issues.json }
nissues() { jq length $st/issues.json }
comments() { [[ -f $st/comments/$1.json ]] && jq length $st/comments/$1.json || print 0 }
body() { jq -r --argjson n $1 '.[] | select(.number == $n) | .body' $st/issues.json }
# 開いた ci-failure の issue を一つ置く。引数は番号と題
put_issue() {
  jq -c --argjson n $1 --arg t "$2" '. + [{number:$n, title:$t, body:"", labels:["ci-failure"], state:"open"}]' \
    $st/issues.json > $st/tmp && mv $st/tmp $st/issues.json
}
# ジョブを足す。引数は名前と結論
job() {
  jq -c --arg n "$1" --arg c "$2" '. + [{name:$n, conclusion:$c, html_url:("https://example.invalid/o/r/actions/runs/42/job/" + (length + 1 | tostring))}]' \
    $st/jobs.json > $st/tmp && mv $st/tmp $st/jobs.json
}

# --- ファイルの形 ---------------------------------------------------------------

# I1
setup; : > $st/items; run_rcf release v1.0.0 $st/items
check "ADR 0166 I1: 空のファイルなら gh を呼ばず終了コード 0" "$code|$(ncalls)" "0|0"
setup; print -rl -- '' '   ' "$(printf '\t')" '' > $st/items; run_rcf release v1.0.0 $st/items
check "ADR 0166 I1: 空行と空白だけの行のファイルなら gh を呼ばず終了コード 0" "$code|$(ncalls)" "0|0"

# I2
setup; run_rcf release v1.0.0 $(items 'cache miss')
check "ADR 0166 I2: 項目が一つで一致する issue が無ければ issue を一つ作る" "$code|$(issues '配布 CI の確認の失敗: v1.0.0')|$(nissues)" "0|1|1"
check "ADR 0166 I2: ラベルの用意を一度、issue の作成を一度だけ呼ぶ" \
  "$(calls '^label create ci-failure --color B60205 --description .* --force$')|$(calls '^issue create')|$(calls '^issue comment')" "1|1|0"
check "ADR 0166 I2: 開いた ci-failure の issue を題で探す" \
  "$(calls '^issue list --state open --label ci-failure --search 配布 CI の確認の失敗: v1.0.0 in:title --json number,title$')" "1"
check "ADR 0166 I2: 本文に項目、コミット、実行の URL がある" \
  "$(body 1 | grep -c -e '^- cache miss$' -e 'abc1234' -e 'https://example.invalid/o/r/actions/runs/1$')" "3"
check "ADR 0166 I2: 作った issue にラベル ci-failure が付く" "$(jq -r '.[0].labels[0]' $st/issues.json)" "ci-failure"
setup; run_rcf fuzz parse $(items 'a' '' 'b  ' '  c')
check "ADR 0166 I2: 項目が三つなら三つの項目を本文に持つ issue を一つ作る" \
  "$code|$(nissues)|$(body 1 | grep -c -e '^- a$' -e '^- b' -e '^-   c$')" "0|1|3"
setup; put_issue 5 '配布 CI の確認の失敗: v1.0.0-rc1'; run_rcf release v1.0.0 $(items 'x')
check "ADR 0166 I2: 題が前方一致だけの issue があっても issue を一つ作る" \
  "$code|$(issues '配布 CI の確認の失敗: v1.0.0')|$(comments 5)" "0|1|0"

# I3
setup; put_issue 4 '定期の fuzz の失敗: parse'; run_rcf fuzz parse $(items 'crash')
check "ADR 0166 I3: 一致する issue が一つならその issue にコメントを一つ足し、作らない" \
  "$code|$(comments 4)|$(nissues)|$(calls '^issue create')" "0|1|1|0"
check "ADR 0166 I3: コメントの本文は I2 と同じく項目、コミット、実行の URL を持つ" \
  "$(jq -r '.[0].body' $st/comments/4.json | grep -c -e '^- crash$' -e 'abc1234' -e 'https://example.invalid/o/r/actions/runs/1$')" "3"
setup; put_issue 7 '定期の fuzz の失敗: parse'; put_issue 3 '定期の fuzz の失敗: parse'; run_rcf fuzz parse $(items 'crash')
check "ADR 0166 I3: 一致する issue が二つ (3 番と 7 番) なら 3 番にだけコメントする" \
  "$code|$(comments 3)|$(comments 7)|$(calls '^issue comment')|$(calls '^issue create')" "0|1|0|1|0"

# I4
local help_text='Usage: bin/report-ci-failure <release|fuzz|scheduled|bench> <name> <failures-file>
       bin/report-ci-failure --run <run-id> <fuzz|scheduled>

Open or update a ci-failure issue for a failed release check, scheduled fuzz run,
scheduled workflow job, or one-off benchmark comparison.
Each line of <failures-file> with a non-blank character is one failed check.
A file without such lines does nothing.
An open ci-failure issue with the same title gets a comment instead of a new issue.
Requires GITHUB_SHA, GITHUB_SERVER_URL, GITHUB_REPOSITORY and GITHUB_RUN_ID.

With --run, read the jobs of a finished Actions run of GH_REPO and open or
update one ci-failure issue for each job whose conclusion is not success,
skipped or neutral. The issue body names the commit and the URL of that run.'
setup; run_rcf --help
check "ADR 0166 I4: --help だけならヘルプを書き、gh を呼ばず終了コード 0" "$code|$(ncalls)" "0|0"
check "ADR 0166 I4: --help の文は ADR の「CLI の呼び出しとヘルプ」のとおり" "$out" "$help_text"
setup; run_rcf nightly x $(items 'a')
check "ADR 0166 I4: 種類が nightly なら gh を呼ばず 0 でない終了コード" "$(( code != 0 ))|$(ncalls)" "1|0"
setup; run_rcf release v1.0.0
check "ADR 0166 I4: 引数が二つなら gh を呼ばず 0 でない終了コード" "$(( code != 0 ))|$(ncalls)" "1|0"
setup; run_rcf release v1.0.0 $(items 'a') extra
check "ADR 0166 I4: 引数が四つなら gh を呼ばず 0 でない終了コード" "$(( code != 0 ))|$(ncalls)" "1|0"
setup; run_rcf release v1.0.0 $st/missing
check "ADR 0166 I4: 失敗の項目のファイルが無ければ gh を呼ばず 0 でない終了コード" "$(( code != 0 ))|$(ncalls)" "1|0"
local v
for v in ENV_SHA ENV_SERVER ENV_REPO ENV_RUN_ID; do
  setup; local saved=${(P)v}; typeset $v=; run_rcf release v1.0.0 $(items 'a'); typeset $v=$saved
  check "ADR 0166 I4: ${${${${v/ENV_SHA/GITHUB_SHA}/ENV_SERVER/GITHUB_SERVER_URL}/ENV_REPO/GITHUB_REPOSITORY}/ENV_RUN_ID/GITHUB_RUN_ID} が空なら gh を呼ばず 0 でない終了コード" \
    "$(( code != 0 ))|$(ncalls)" "1|0"
done

# I5 (ファイルの形)
setup; FAKE_GH_FAIL='issue list' run_rcf release v1.0.0 $(items 'a')
check "ADR 0166 I5: gh issue list が失敗したら作成もコメントも呼ばず 0 でない終了コード" \
  "$(( code != 0 ))|$(calls '^issue create')|$(calls '^issue comment')" "1|0|0"
setup; FAKE_GH_FAIL='label create' run_rcf release v1.0.0 $(items 'a')
check "ADR 0166 I5: gh label create が失敗したら後の gh を呼ばず 0 でない終了コード" "$(( code != 0 ))|$(ncalls)" "1|1"

# I6 (ファイルの形)
local kind expected
for kind expected in release '配布 CI の確認の失敗: x' fuzz '定期の fuzz の失敗: x' scheduled '定期の CI の失敗: x' bench 'ベンチマークの比較の失敗: x'; do
  setup; run_rcf $kind x $(items 'a')
  check "ADR 0166 I6: 種類 $kind、名前 x の題は「$expected」" "$code|$(jq -r '.[0].title' $st/issues.json)" "0|$expected"
done

# --- 実行の形 -------------------------------------------------------------------

# I7
setup; job build success; job lint skipped; job docs neutral; run_rcf --run 42 scheduled
check "ADR 0166 I7: ジョブがすべて success か skipped か neutral なら issue を探さず終了コード 0" \
  "$code|$(calls '^issue')|$(calls '^label')" "0|0|0"
check "ADR 0166 I7: 実行とジョブを gh api で読む" \
  "$(calls '^api repos/{owner}/{repo}/actions/runs/42$')|$(calls '^api repos/{owner}/{repo}/actions/runs/42/jobs?per_page=100 --paginate --slurp$')" "1|1"
setup; job a failure; job b cancelled; job c success; run_rcf --run 42 scheduled
check "ADR 0166 I7: failure が一つ、cancelled が一つ、success が一つなら issue の作成かコメントが二つ" \
  "$code|$(( $(calls '^issue create') + $(calls '^issue comment') ))" "0|2"
check "ADR 0166 I7: 二つの issue の題は違う" "$(jq -r '[.[].title] | unique | length' $st/issues.json)" "2"
setup; job a failure; job a failure; run_rcf --run 42 fuzz
check "ADR 0166 I7: 名前が同じ failure が二つなら issue を一つ作り、それに一つコメントする" \
  "$code|$(nissues)|$(calls '^issue create')|$(comments 1)" "0|1|1|1"
setup; for v in {1..100}; do job "j$v" success; done; job late failure; run_rcf --run 42 scheduled
check "ADR 0166 I7: ジョブが 101 個で二ページ目の一つだけ failure なら issue の作成かコメントが一つ" \
  "$code|$(( $(calls '^issue create') + $(calls '^issue comment') ))|$(jq -r '.[0].title' $st/issues.json)" "0|1|定期の CI の失敗: x.yml/late"

# I6 (実行の形)
setup; job j failure; run_rcf --run 42 scheduled
check "ADR 0166 I6: 実行の形で path が .github/workflows/x.yml、ジョブ j が failure、種類 scheduled の題は「定期の CI の失敗: x.yml/j」" \
  "$code|$(jq -r '.[0].title' $st/issues.json)" "0|定期の CI の失敗: x.yml/j"
setup; job 'fuzz (subset)' failure; run_rcf --run 42 fuzz
check "ADR 0166 I6: 実行の形で種類 fuzz の名前はジョブの名前" "$code|$(jq -r '.[0].title' $st/issues.json)" "0|定期の fuzz の失敗: fuzz (subset)"

# I8
setup; job j timed_out; ENV_SHA=envsha111 ENV_RUN_ID=777 run_rcf --run 42 scheduled
check "ADR 0166 I8: 本文に見張られた実行の head_sha と html_url がある" \
  "$code|$(body 1 | grep -c -e 'runsha999' -e 'https://example.invalid/o/r/actions/runs/42$')" "0|2"
check "ADR 0166 I8: 本文は環境変数の GITHUB_SHA と GITHUB_RUN_ID を使わない" "$(body 1 | grep -c -e envsha111 -e 'runs/777')" "0"
check "ADR 0166 I8: 本文の項目は <ジョブの名前>: <結論> (<ジョブの URL>)" \
  "$(body 1 | grep -c -x -- '- j: timed_out (https://example.invalid/o/r/actions/runs/42/job/1)')" "1"

# I5 (実行の形)
setup; job a failure; job b failure; FAKE_GH_FAIL='issue create' run_rcf --run 42 scheduled
check "ADR 0166 I5: 一つ目の issue create が失敗したら二つ目の issue を書かず 0 でない終了コード" \
  "$(( code != 0 ))|$(calls '^issue create')|$(calls '^issue comment')|$(calls 'x.yml/b')" "1|1|0|0"
setup; job a failure; job b failure; put_issue 9 '定期の CI の失敗: x.yml/b'; FAKE_GH_FAIL='--search 定期の CI の失敗: x.yml/b' run_rcf --run 42 scheduled
check "ADR 0166 I5: 前のジョブの issue を書いた後に失敗したら後のジョブの issue を書かず 0 でない終了コード" \
  "$(( code != 0 ))|$(calls '^issue create')|$(comments 9)" "1|1|0"
setup; job a failure; FAKE_GH_FAIL='/jobs' run_rcf --run 42 scheduled
check "ADR 0166 I5: ジョブを読む gh api が失敗したら issue を探さず 0 でない終了コード" "$(( code != 0 ))|$(calls '^issue')" "1|0"

# I9
setup; job a failure; run_rcf --run 1
check "ADR 0166 I9: --run 1 だけ (種類が無い) なら gh を呼ばず 0 でない終了コード" "$(( code != 0 ))|$(ncalls)" "1|0"
setup; job a failure; run_rcf --run 1 scheduled extra
check "ADR 0166 I9: --run の後の引数が三つなら gh を呼ばず 0 でない終了コード" "$(( code != 0 ))|$(ncalls)" "1|0"
setup; job a failure; run_rcf --run 42 release
check "ADR 0166 I9: 実行の形で種類が release なら gh を呼ばず 0 でない終了コード" "$(( code != 0 ))|$(ncalls)" "1|0"
for v in abc 0 -1 1.5 ''; do
  setup; job a failure; run_rcf --run "$v" scheduled
  check "ADR 0166 I9: 実行の番号が ${(q+)v} なら gh を呼ばず 0 でない終了コード" "$(( code != 0 ))|$(ncalls)" "1|0"
done
setup; job a failure; ENV_GH_REPO= run_rcf --run 42 scheduled
check "ADR 0166 I9: GH_REPO が空なら gh を呼ばず 0 でない終了コード" "$(( code != 0 ))|$(ncalls)" "1|0"

print
(( failures > 0 )) && { print "$failures failed"; exit 1 }
print "all passed"
