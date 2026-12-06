# ADR 0153: Cargo のデバッグ情報削減と APFS クローンによる worktree 向け target 分離

Status: accepted

## 文脈

複数の Rust リポジトリでエージェントが多数の worktree を立てて並列に作業すると、各リポジトリや worktree の `target` が数 GB に膨らむ。
一方で `CARGO_TARGET_DIR` を worktree 間で 1 箇所に共有すると、安定版の Cargo ではディレクトリ全体が `.cargo-lock` で排他ロックされるため、複数エージェントの並列ビルドやテストが直列化される。

そのため、外部ツールを追加せず、APFS の Copy-on-Write クローンと Cargo 標準設定だけで、ロック競合を起こさずにディスク使用量と再ビルド時間を抑える仕組みを整える。

## 調査した事項

- 手元のファイルシステムは APFS であり、macOS 標準の `/bin/cp` は Copy-on-Write クローンを作る `-c` オプションを持つ (`/bin/cp` のヘルプと `diskutil info /` で確認)。
- 手元の `cargo 1.100.0` では `~/.cargo/config.toml` が未作成であり、`[profile.dev]` の `debug = "line-tables-only"` と `[profile.dev.package."*"]` の `debug = 0` を同時に指定しても警告やエラーなく設定できることを一時プロジェクトの `cargo check` で確認した。
- 一時プロジェクトで `/bin/cp -Rc` により `target` を複製したところ、複製先に `debug/.cargo-lock` も複製されることを確認した。
- `sofel/target` (5.6 GB) の実態を確認したところ、`target/wt/` の下に linked worktree が置かれていた。親の `target` をそのまま複製すると、配下の別 worktree まで巻き込むおそれがある。
- 手元の `shem/target/debug` (3.9 GB) の内訳では、`build/` が 3.5 GB、`incremental/` が 422 MB であり、最終バイナリは 4.6 MB だった。
- Cargo 1.100.0 にはユニット単位のロックを行う `-Z fine-grain-locking` があるが、unstable 機能であり stable ツールチェーンだけでは使えない。
- 既存の `bin/workspace-cleanup` ([ADR 0149](0149-workspace-cleanup-skill.md)) は、各 checkout 直下の `target` (`CACHEDIR.TAG` 付き、シンボリックリンクと `.git` なし、3 日未更新) を片付け対象にしている。
- Cargo 1.88 で安定化された `cache.auto-clean-frequency` は、`~/.cargo` 内のグローバルキャッシュを自動掃除する頻度を指定でき、`cargo 1.100.0` で `"12 hours"` が警告やエラーなく通ることを確認した (`target/` 自体は対象外)。

## 実装すること

- `cargo/config.toml` を作り、次のプロファイル設定を置く。`flake.nix` の `home.file` に `".cargo/config.toml".source = link "cargo/config.toml";` を追加する。
  - `[profile.dev]` に `debug = "line-tables-only"` を設定し、自クレートのバックトレースのファイル名と行番号は残す。
  - `[profile.dev.package."*"]` に `debug = 0` を設定し、依存クレートのデバッグ情報を省く。
  - `[cache]` に `auto-clean-frequency = "12 hours"` を設定し、グローバルキャッシュの自動掃除を 12 時間ごとに動かす。
- `bin/cargo-clone-target` (POSIX `sh`) を作る。使い方は `cargo-clone-target [WORKTREE_DIR]` (省略時は `.`) とし、次の動作を行う。
  - 対象ディレクトリが linked worktree であり、`Cargo.toml` が存在することを確かめる。メインの checkout 自身である場合は何もせず終了コード 0 で終わる。
  - メインの checkout の `target` に Cargo の `CACHEDIR.TAG` (`Signature: 8a477f597d28d172789f06886806bc55`) があり、かつ複製先の `target` がまだ存在しないときだけ複製を進める。
  - メインの checkout の `target` 配下の `.cargo-lock` を `/usr/sbin/lsof` で調べ、開いているプロセスがあれば複製せずメッセージを出して終了コード 0 で終わる。
  - メインの checkout の `target` 直下の要素を、複製先ディレクトリ直下に作った一時ディレクトリへ `/bin/cp -Rc` (環境変数 `CARGO_CLONE_CP` があればそのコマンド) で複製する。ただし、シンボリックリンクと、その配下に登録済み worktree パスまたは `.git` を含むディレクトリは除外する。
  - 複製した一時ディレクトリ内の `.cargo-lock` を削除したうえで、`mv` により複製先の `target` へ切り替える。途中で失敗した場合は一時ディレクトリを削除する。
- `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「Rust」節に、worktree で `cargo` を動かす前に `cargo-clone-target` を使えることと、使い捨ての worktree では `CARGO_INCREMENTAL=0` を付けて `incremental/` の肥大化を抑えることを追記する。
- `.github/workflows/ci.yml` の `shellcheck` に `bin/cargo-clone-target` を追加する。
- `zsh/tests/cargo-clone-target.test.zsh` を追加する。
- `docs/specifications.md` の「設定ファイルの配置」表とコマンドの説明に `~/.cargo/config.toml` と `bin/cargo-clone-target` を追加する。

## 実装しないこと

- `sccache` などの外部キャッシュツールを導入すること。
- `CARGO_TARGET_DIR` を全 worktree で 1 箇所に共有すること (ロック競合が起きるため)。
- `-Z fine-grain-locking` や `[unstable] gc` など unstable 機能を使うこと。
- 既存の `bin/orch` の worktree 作成処理を変更すること (`cargo-clone-target` は独立したコマンドとして保ち、エージェントや手動から必要なときに呼ぶ)。
- 全環境に無条件で `CARGO_INCREMENTAL=0` を設定すること (通常開発時のインクリメンタルビルドを妨げないため)。

## 不変条件

- I1: `bin/cargo-clone-target` は、メイン checkout の `target` に `CACHEDIR.TAG` があり、ロック中の `.cargo-lock` が無く、対象 linked worktree に `target` がまだ無いとき、対象 worktree 直下に `target` を作成し、コピーしたすべての `.cargo-lock` を削除する。
- I2: `bin/cargo-clone-target` は、メイン checkout の `target` 直下にシンボリックリンクや worktree ディレクトリ (または `.git` を含むディレクトリ) が混在していても、それらを複製対象から除外する。
- I3: `bin/cargo-clone-target` は、対象がメイン checkout 自身であるとき、対象 worktree に既に `target` があるとき、`Cargo.toml` または親の正規 `target` が無いとき、または親の `.cargo-lock` が使用中のときは、既存の `target` に触れず何も残さずに終了コード 0 で終わる。
- I4: `bin/cargo-clone-target` は、複製途中で失敗したとき、対象 worktree 直下に作りかけの `target` を残さず非 0 で終了する。

境界の入力:

| 入力 | 期待 | 不変条件 |
| --- | --- | --- |
| 正規 `target` と `.cargo-lock` がある親から linked worktree へ複製 | `target` ができ、`.cargo-lock` が消えている | I1 |
| 親の `target` 直下に登録済み worktree (`target/wt`) とシンボリックリンクがある | それらを除いた中身だけが複製される | I2 |
| 親の `.cargo-lock` を開いているプロセスがある | 複製せず終了コード 0 | I3 |
| 対象ディレクトリがメイン checkout 自身、または既に `target` がある | 変更せず終了コード 0 | I3 |
| 親の `target` に `CACHEDIR.TAG` が無い、または `Cargo.toml` が無い | 複製せず終了コード 0 | I3 |
| 複製コマンドが失敗する | `target` も一時ディレクトリも残さず非 0 | I4 |

## 受けいれ条件

- A1: `zsh/tests/cargo-clone-target.test.zsh` が `I1`〜`I4` のすべてのケースを通す。
- A2: `cargo/config.toml` を使った一時 Cargo プロジェクトで `cargo check` が警告やエラーなく通る。
- A3: `flake.nix` の `home.file` に `.cargo/config.toml` が定義され、`nix flake check --no-build` が通る。
- A4: `.claude/CLAUDE.md`、`codex/AGENTS.md`、`gemini/GEMINI.md` の「Rust」節が一致している。
- A5: switch 後に `~/.cargo/config.toml` が dotfiles を指すこと、および実リポジトリの worktree で `cargo-clone-target` が動くこと (手動確認)。

## テスト設計

- A1: 先に `zsh/tests/cargo-clone-target.test.zsh` を書いて失敗を確かめてから `bin/cargo-clone-target` を実装し、実装後に `zsh zsh/tests/cargo-clone-target.test.zsh` の全件通過を確かめる (Linux CI 上では `CARGO_CLONE_CP="cp -R"` でロジックを検証し、macOS 上では既定の `/bin/cp -Rc` で APFS クローンを検証する)。
- A2: `CARGO_HOME` を切り替えた一時プロジェクトで `cargo check` が終了コード 0 で通ることを確かめる。
- A3: `nix flake check --no-build --offline` で `flake.nix` の評価が通ることを確かめる。
- A4: 3 ファイルの該当箇所の差分が無いことを確かめる。
- A5 (手動確認): メンテナーが `sudo darwin-rebuild switch --flake ~/dotfiles#dione` を実行した後、`ls -l ~/.cargo/config.toml` が dotfiles を指すことを確かめる。

## トレードオフ

- `debug = "line-tables-only"` と依存の `debug = 0` により、デバッガで依存クレートやローカル変数の詳細を見るには該当リポジトリの `Cargo.toml` で上書きするか環境変数で戻す必要がある。
- `/bin/cp -Rc` は親 checkout で一度依存クレートをビルド済みであることが前提であり、親が未ビルドなら worktree 側で通常どおりビルドされる。
- `target` の中に別ディレクトリとして複製するため、worktree ごとに変更したクレートの差分ブロックとメタデータ分の容量は増えるが、既存の `bin/workspace-cleanup` で 3 日後に自動回収できる。

## 参考文献

- [The Cargo Book: Profiles](https://doc.rust-lang.org/cargo/reference/profiles.html#debug)
- [The Cargo Book: Configuration (`cache.auto-clean-frequency`)](https://doc.rust-lang.org/cargo/reference/config.html#cacheauto-clean-frequency)
- [The Cargo Book: Build Cache](https://doc.rust-lang.org/cargo/reference/build-cache.html)
- [The Cargo Book: Unstable Features (`fine-grain-locking`)](https://doc.rust-lang.org/cargo/reference/unstable.html#fine-grain-locking)
- dotfiles の [ADR 0149](0149-workspace-cleanup-skill.md)
