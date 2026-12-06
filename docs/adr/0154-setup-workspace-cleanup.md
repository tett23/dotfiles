# ADR 0154: 新しいマシンのセットアップで workspace-cleanup の依存と LaunchAgent を冪等に入れる

Status: accepted

## 文脈

[ADR 0149](0149-workspace-cleanup-skill.md) で `bin/workspace-cleanup` と `launchd/com.tett23.workspace-cleanup.plist` を追加した際は、`worktree-cleaner` の配置と LaunchAgent の登録をメンテナーの手順として `README.md` に置いていた。
そのため、新しいマシンで `install.sh` と `bootstrap.sh` を実行しても、`worktree-cleaner` と `com.tett23.workspace-cleanup` の定期実行が入らない状態だった。

指示者から、これらをセットアップ時に冪等に入れるよう求められた。

## 調査した事項

- `install.sh` は `bootstrap.sh` (`sudo darwin-rebuild switch`) の後で `mise install`、`ghcup` による Haskell 環境構築、`git config core.hooksPath .githooks` を順に実行する。画面にログインしていない環境で `bootstrap.sh` が LaunchAgent の登録に失敗した場合は、ログイン後に `sudo darwin-rebuild switch` を実行するよう案内する仕組み (`has_gui_session`、[ADR 0024](0024-orch-models-and-headless-install.md)) が既に組み込まれている。
- `tett23/worktree-cleaner` は公開リポジトリ (`isPrivate: false`) であり、`Cargo.toml` と `Cargo.lock` を持つ一方、GitHub Releases にはバイナリが公開されていない (`gh release list` が空)。
- 手元の `~/.local/.crates.toml` にはローカルの作業コピー (`path+file://...`) から入れた `worktree-cleaner` が記録されており、`--force` なしの `cargo install --git` を既存バイナリに対して実行するとソース不一致で失敗するおそれがある。
- `flake.nix` の `home-manager` モジュールは `launchd.agents.<名前>` を持ち、`setupLaunchAgents` の有効化スクリプトで既存 plist の `launchctl bootout`、ファイル配置、`launchctl bootstrap` を冪等に行う (`nix eval` で確認)。`StartCalendarInterval` は `{ Hour = 4; Minute = 30; }` を受け付ける。

## 実装すること

- `flake.nix` の `homeModule` に `launchd.agents.workspace-cleanup` を追加し、ラベルを `com.tett23.workspace-cleanup`、実行時刻を毎日 4 時 30 分、引数を `${dotfilesDirectory}/bin/workspace-cleanup --apply --worktree-root ${homeDirectory}/.codex/worktrees ${homeDirectory}/repositories/src/github.com/tett23`、`PATH` を `${homeDirectory}/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin`、ログ先を `${homeDirectory}/Library/Logs/workspace-cleanup.log` とする。
- `launchd/com.tett23.workspace-cleanup.plist` を削除し、`flake.nix` からの生成へ一本化する。
- `install.sh` に `install_worktree_cleaner` を追加し、`install_mise_tools` の後に実行する。
  - `$HOME/.local/bin/worktree-cleaner` が既に実行可能であれば何もせずログを出して終了コード 0 で戻る (冪等性の確保)。
  - 未導入の場合は、`mise exec -- cargo install --git "${WORKTREE_CLEANER_REPO}" --locked --root "$HOME/.local"` (`WORKTREE_CLEANER_REPO` の既定値は `https://github.com/tett23/worktree-cleaner.git`) を実行する。`mise` が無い場合や導入失敗時は警告を出して続行する。
  - `DOTFILES_INSTALL_TEST=1` で source されたときは `main` を自動実行しないようにし、単体テスト可能にする。
- `zsh/tests/install.test.zsh` を追加する。
- `README.md` と `docs/specifications.md` を更新し、セットアップで自動設定されることと [ADR 0154](0154-setup-workspace-cleanup.md) の参照を記す。
- 採択時に [ADR 0149](0149-workspace-cleanup-skill.md) のステータスを `superseded [{"part":"実装すること (LaunchAgent の登録方法と worktree-cleaner の導入)","by":["docs/adr/0154-setup-workspace-cleanup.md"]}]` にする。

## 実装しないこと

- `nix/pkgs/` で Rust パッケージを自前定義すること (`nix/pkgs/` は Homebrew cask 由来の GUI アプリ用であり、`bin/update-nix` と `sources.json` の仕組みと責務が異なるため)。
- 既存の `~/.local/bin/worktree-cleaner` を毎回 `--force` で上書きすること (ローカル版を含む導入済みバイナリを保護し、再実行時のネットワーク通信と再ビルドを避けるため)。

## 不変条件

- I1: `install_worktree_cleaner` は、`$HOME/.local/bin/worktree-cleaner` が未導入で `mise` が利用できるとき、`mise exec -- cargo install --git <リポジトリ> --locked --root "$HOME/.local"` を一度だけ実行する。
- I2: `install_worktree_cleaner` は、`$HOME/.local/bin/worktree-cleaner` が既に実行可能で存在するとき、`mise` や `cargo` を呼び出さずに終了コード 0 で戻る。
- I3: `install_worktree_cleaner` は、`mise` が見つからないときや `cargo install` が失敗したときも、警告を標準エラーに出して終了コード 0 で戻る。

境界の入力:

| 入力 | 期待 | 不変条件 |
| --- | --- | --- |
| `$HOME/.local/bin/worktree-cleaner` 無し、`mise` あり | `cargo install` を 1 回呼び、実行ファイルが入る | I1 |
| `$HOME/.local/bin/worktree-cleaner` 導入済みの状態で再実行 | `mise` を呼ばず 0 回、終了コード 0 | I2 |
| `mise` が無い環境 | `cargo install` を呼ばず、警告を出して終了コード 0 | I3 |
| `cargo install` が非 0 で失敗 | 警告を出して終了コード 0 | I3 |

## 受けいれ条件

- A1: `zsh/tests/install.test.zsh` が `I1`〜`I3` のすべてのケースを通す。
- A2: `flake.nix` の `launchd.agents.workspace-cleanup` の評価結果が従来の plist と同じ引数、時刻、環境変数、ログ先を持ち、`nix flake check --no-build --offline` が通る。
- A3: `install.sh` が `shellcheck` の対象として互換な POSIX `sh` 構文で書かれている。
- A4: switch 後に `launchctl print "gui/$(id -u)/com.tett23.workspace-cleanup"` が home-manager 管理の plist を指すこと、および `install.sh` 再実行時に `worktree-cleaner` がスキップされること (手動確認)。

## テスト設計

- A1: 先に `zsh/tests/install.test.zsh` を書いて失敗を確かめてから `install.sh` を実装し、実装後に `zsh zsh/tests/install.test.zsh` の全件通過を確かめる。
- A2: `nix eval --json '.#darwinConfigurations.dione.config.home-manager.users.tett23.launchd.agents.workspace-cleanup'` と `nix flake check --no-build --offline` で確かめる。
- A3: `sh -n install.sh` で構文を確かめ、CI の `shellcheck` ジョブで静的解析を通す。
- A4 (手動確認): メンテナーが `sudo darwin-rebuild switch --flake ~/dotfiles#dione` を実行した後、`launchctl print "gui/$(id -u)/com.tett23.workspace-cleanup"` と `install.sh` 相当の再実行でエラーが出ないことを確かめる。

## トレードオフ

- `worktree-cleaner` は既存のバイナリがあれば更新しないため、新しい版へ上げたいときは手動で `cargo install --force` などで入れ直す必要がある。その代わり、`install.sh` の再実行は速く冪等でオフライン時にも壊れない。
- `launchd.agents` の適用は `bootstrap.sh` (`darwin-rebuild switch`) に寄せるため、GUI ログインしていないセッションでの初回実行時は、既存の `colima` と同じくログイン後の `darwin-rebuild switch` が必要になる。

## 参考文献

- dotfiles の `install.sh`、`bootstrap.sh`、`flake.nix`、[ADR 0024](0024-orch-models-and-headless-install.md)、[ADR 0149](0149-workspace-cleanup-skill.md)
- `home-manager` の `launchd.agents` (`nix eval` で確認)
