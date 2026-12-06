# ADR 0155: /private/tmp の古い一時ファイルを LaunchAgent で定期的に片付ける

Status: proposed

## 文脈

macOS 環境の `/private/tmp` に検証用の一時ディレクトリなどが残り続け、合計 129 GB（直下 1,354 エントリ、最大で単一ディレクトリ 17 GB）に達していた。
この macOS 環境には `/etc/periodic/daily` の仕組みが無く、再起動しない限り `/private/tmp` が減らない。

一方で `/private/tmp` には、`root` など他ユーザー所有のディレクトリやパイプ、`codex-browser-use` の UNIX ドメインソケット、IPC 用の名前付きパイプなど削除してはいけない項目が混在している。
そのため、[ADR 0149](0149-workspace-cleanup-skill.md) の `bin/workspace-cleanup` と同様の安全条件を備えた独立したスクリプト `bin/tmp-cleanup` と、毎日実行する LaunchAgent を追加する。

## 調査した事項

- 現在の `/private/tmp` には、17 GB や 15 GB の検証用一時ディレクトリが大半を占める一方、`root` 所有の `/private/tmp/powerlog` や `/private/tmp/jp_co_roland_RDUSB021ADev_SF`、`codex-browser-use/*.sock`、各種 IPC パイプが存在する (`du`、`find` で確認)。
- `/etc/periodic/daily` はこの環境に存在しない。
- macOS 標準の `/usr/bin/find` で `-mtime -3` を指定すると、72 時間未満に更新された項目のみが一致し、74 時間前の項目は除外されることを実コマンドで確かめた (`-mtime -3` は GNU `find` でも同様に動作する)。
- `flake.nix` の `home-manager` は `launchd.agents.<名前>` により LaunchAgent の配置と登録を冪等に行える ([ADR 0154](0154-setup-workspace-cleanup.md))。

## 実装すること

- `bin/tmp-cleanup` (bash、`set -u`) を作る。使い方は `tmp-cleanup [--apply] [--min-days N] [DIR]` とし、既定の `DIR` は `/private/tmp`、既定の `--min-days` は `3` (72 時間) とする。
  - `--apply` を渡さないときは候補を `candidate\t<パス>` で表示するだけで何も削除しない。`--apply` を渡したときだけ削除する。
  - 対象 `DIR` は `cd -P && pwd -P` で実体パスに解決し、`/` は拒否して終了コード 2 で終わる。`--min-days` が整数でない場合や不正な引数も終了コード 2 で終わる。
  - 対象 `DIR` 直下のうち、現在ユーザー (`id -u`) が所有する通常ファイルとディレクトリのみを候補として検査する。シンボリックリンク、ソケット、名前付きパイプ、制御文字やバックスラッシュを含む名前、他ユーザー所有の項目はスキップする。
  - トップレベル項目自体、またはディレクトリ配下のいずれかに、保護期間内 (`-mtime -<N>`) の更新、シンボリックリンク、ソケット、名前付きパイプ、他ユーザー所有の項目が含まれる場合は保持する。`find` が失敗した場合も安全側で保持する。
  - `/usr/sbin/lsof` (存在しない環境では `PATH` 上の `lsof`、テスト用に `TMP_CLEANUP_LSOF` で差し替え可能) で現在ユーザーが開いているファイル一覧を取得し、対象パス自体または配下のパスが開かれている場合は保持する。`lsof` が取得できない場合は削除せず終了コード 1 で終わる。
  - `--apply` での削除時は、自分所有の読み取り専用ファイルでも片付けられるよう `chmod -R u+rwX` を試みたうえで `rm -rf` で削除する。
- `flake.nix` の `homeModule` に `launchd.agents.tmp-cleanup` (`Label = "com.tett23.tmp-cleanup"`) を追加し、毎日 4 時 45 分 (`workspace-cleanup` の 15 分後) に `${dotfilesDirectory}/bin/tmp-cleanup --apply /private/tmp` を実行させ、ログを `${homeDirectory}/Library/Logs/tmp-cleanup.log` に出す。
- `.github/workflows/ci.yml` の `shellcheck` に `bin/tmp-cleanup` を追加する。
- `zsh/tests/tmp-cleanup.test.zsh` を追加する。
- `docs/specifications.md` に `bin/tmp-cleanup` と `com.tett23.tmp-cleanup` の仕様を追記する。

## 実装しないこと

- 他ユーザー (`root` 等) 所有のファイルを `sudo` 等で削除すること。
- `/var/folders` など `/private/tmp` 以外のシステム一時ディレクトリを対象に含めること。
- 既存の `bin/workspace-cleanup` に `/private/tmp` の掃除を混ぜること (責務を分離するため独立したコマンドと LaunchAgent にする)。

## 不変条件

- I1: `bin/tmp-cleanup` は `--apply` 無しのプレビューで一切のファイルやディレクトリを削除しない。
- I2: `bin/tmp-cleanup` は `--apply` 時、経過時間 (`--min-days` 既定 3 日以上) を超えた自分所有の安全な通常ファイルとディレクトリのみを削除し、保護期間内に更新された項目 (ディレクトリ内の新しいファイルを含む) は保持する。
- I3: `bin/tmp-cleanup` は、シンボリックリンク、ソケット、名前付きパイプ (ディレクトリ配下に含む場合も含む)、および `lsof` でプロセスが使用中の項目を保持する。
- I4: `bin/tmp-cleanup` は、対象ディレクトリが `/` のとき、`--min-days` が不正値のとき、または `lsof` が失敗したとき、何も削除せず非 0 で終わる。

境界の入力:

| 入力 | 期待 | 不変条件 |
| --- | --- | --- |
| 4 日前の自分所有ファイルとディレクトリ (プレビュー) | 候補を表示しファイルを保持する | I1 |
| 4 日前の自分所有ファイルとディレクトリ (`--apply`) | 削除される | I2 |
| 親は 4 日前だが配下に 1 日前のファイルを含むディレクトリ | 保持される | I2 |
| 配下にソケット、名前付きパイプ、またはシンボリックリンクを含むディレクトリ | 保持される | I3 |
| トップレベルのソケット、パイプ、シンボリックリンク | 保持される | I3 |
| プロセスがディレクトリまたは配下のファイルを開いている (`lsof` 一致) | 保持される | I3 |
| 対象ディレクトリに `/` を指定、または `lsof` が失敗 | 何も削除せず非 0 | I4 |

## 受けいれ条件

- A1: `zsh/tests/tmp-cleanup.test.zsh` が `I1`〜`I4` のすべてのケースを通す。
- A2: `flake.nix` の `launchd.agents.tmp-cleanup` の評価結果が正しい引数、時刻 (4 時 45 分)、ログ先を持ち、`nix flake check --no-build --offline` が通る。
- A3: `bash -n bin/tmp-cleanup` が通り、`.github/workflows/ci.yml` の `shellcheck` 対象に登録されている。
- A4: switch 後に `launchctl print "gui/$(id -u)/com.tett23.tmp-cleanup"` で登録を確認し、実 `/private/tmp` に対するプレビュー (`bin/tmp-cleanup /private/tmp`) が古いディレクトリのみを候補に出しソケットや使用中ファイルを除外すること (手動確認)。

## テスト設計

- A1: 先に `zsh/tests/tmp-cleanup.test.zsh` を書いて失敗を確かめてから `bin/tmp-cleanup` を実装し、実装後に `zsh zsh/tests/tmp-cleanup.test.zsh` の全件通過を確かめる。
- A2: `nix eval --json '.#darwinConfigurations.dione.config.home-manager.users.tett23.launchd.agents.tmp-cleanup'` と `nix flake check --no-build --offline` で確かめる。
- A3: `bash -n bin/tmp-cleanup` を確かめ、CI の `shellcheck` ジョブで静的解析を通す。
- A4 (手動確認): メンテナーが `sudo darwin-rebuild switch --flake ~/dotfiles#dione` を実行した後、`launchctl print "gui/$(id -u)/com.tett23.tmp-cleanup"` と `bin/tmp-cleanup /private/tmp` (プレビュー) の出力を確かめる。

## トレードオフ

- `atime` (最終アクセス時刻) ではなく `mtime` で経過時間を判定するため、作成後に一度も書き換えず読み取りだけ続けているファイルでも、プロセスが開いていなければ 3 日後に削除対象になる。
- 毎日 4 時 45 分の実行時にマシンがスリープ中だった場合、macOS の `StartCalendarInterval` の仕様どおりスリープ復帰後にまとめて実行される。

## 参考文献

- [Apple `launchd.plist(5)` (`StartCalendarInterval`)](https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/ScheduledJobs.html)
- dotfiles の [ADR 0149](0149-workspace-cleanup-skill.md)、[ADR 0154](0154-setup-workspace-cleanup.md)
