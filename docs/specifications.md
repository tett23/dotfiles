# dotfiles の仕様

このリポジトリが現在どう動くかをまとめる。経緯と判断の理由は [docs/adr](adr) を参照。
ADR で仕様が変わったら、この文書と [README](../README.md) を同時に更新する。

## 対象

- macOS (Apple Silicon)。nix-darwin のホスト名は `dione`。
- 置き場所は `~/dotfiles` (環境変数 `DOTFILES`)。tmux・Claude Code の設定・`flake.nix` がこの場所を前提にしている。

## インストール

```sh
curl -fsSL https://raw.githubusercontent.com/tett23/dotfiles/HEAD/install.sh | sh
```

`install.sh` は冪等で、次を順に行う ([ADR 0001](adr/0001-curl-sh-install.md))。失敗したら同じコマンドを再実行する。

1. Xcode Command Line Tools を入れる。
2. `~/dotfiles` に HTTPS で clone する。その後 `origin` を SSH の URL
   (`git@github.com:tett23/dotfiles.git`) に切り替える ([ADR 0016](adr/0016-ssh-origin-after-install.md))。
3. `bootstrap.sh` を実行する: Nix (Determinate Systems のインストーラ) を入れ、nix-darwin を適用する
   (初回は `nix run` で flake.lock に固定した nix-darwin を使う。[ADR 0017](adr/0017-fix-bootstrap-first-darwin-rebuild.md))。
   Nix のインストーラは、版を固定した URL から一時ファイルに取り、`sha256` が `bootstrap.sh` に書いた値と一致するときだけ動かす (一致しなければ終了コード 1 で終わる。[ADR 0141](adr/0141-ci-actions-lockfile-and-installer-hash.md))。
4. `mise install` で言語とツールを入れる。
5. mise で入れた ghcup で、Haskell の ghc・cabal の `latest` を入れて既定にする ([ADR 0050](adr/0050-ghc-cabal-via-ghcup.md))。
6. `worktree-cleaner` が `~/.local/bin/worktree-cleaner` に無ければ、`mise exec -- cargo install --git https://github.com/tett23/worktree-cleaner.git --locked --root "$HOME/.local"` で入れる ([ADR 0154](adr/0154-setup-workspace-cleanup.md))。
7. git の hook (`.githooks`) を有効にする ([ADR 0032](adr/0032-adr-guard.md))。

- `DOTFILES` / `DOTFILES_REPO` / `DOTFILES_BRANCH` / `DOTFILES_REMOTE` で clone 先などを上書きできる。
  `DOTFILES_SKIP_HASKELL=1` で、5 (ghc は大きい) を省ける。
- 画面にログインしていない状態 (SSH 越しなど) では LaunchAgent (colima) を登録できない。この場合は警告を出して
  `mise install` まで進め、ログイン後に `sudo darwin-rebuild switch --flake ~/dotfiles#dione` を実行するよう案内する。
  ログインしている状態で `bootstrap.sh` が失敗したときはそこで止まる ([ADR 0024](adr/0024-orch-models-and-headless-install.md))。

## 依存の管理

- 依存の一覧は [dependencies.md](../dependencies.md) が一次ソース。
- CLI・GUI アプリ・macOS の設定は Nix (nix-darwin と、そのモジュールとしての home-manager) で管理する。
  Homebrew は使わない ([ADR 0012](adr/0012-remove-homebrew.md))。
  - nixpkgs に無いアプリ (Claude デスクトップ、AquaSKK) は `nix/pkgs/` に自前のパッケージを置く。
  - Docker は colima で動かし、home-manager の LaunchAgent で常駐させる。既定のプロファイルの VM の設定 (CPU 2、メモリ 2GiB、ディスク 100GiB など) は
    `flake.nix` の `services.colima.profiles.default.settings` に書き、`~/.colima/default/colima.yaml` は読み取り専用になる。ほかのプロファイルは管理しない ([ADR 0113](adr/0113-colima-settings-in-flake.md))。
  - Alloy は nixpkgs の `alloy6` (コマンドは `alloy6`。nixpkgs の `jre` で動く) を入れる ([ADR 0103](adr/0103-java-and-alloy.md))。
  - SMT ソルバーの Z3 は nixpkgs の `z3` を入れる ([ADR 0105](adr/0105-z3.md))。
  - Lean のツールチェーンを管理する elan は nixpkgs の `elan` を入れる ([ADR 0120](adr/0120-elan.md))。
  - TLA+ のモデル検査器 TLC は nixpkgs の `tlaplus` (コマンドは `tlc`) を入れる ([ADR 0179](adr/0179-tlc-via-nix.md))。
- 言語とツールは mise で管理する (`mise/config.toml`。すべて `latest`)。Haskell の ghc・cabal は mise で入れた ghcup で入れ、
  `install.sh` と `bin/update-mise` が ghcup の `latest` を入れて既定にする ([ADR 0050](adr/0050-ghc-cabal-via-ghcup.md))。
  VSCode の Haskell 拡張も mise の ghcup を使い、ghcup の自動の更新はしない。stack は入れない ([ADR 0056](adr/0056-remove-old-ghcup-and-stack.md))。
  Java も mise で入れる ([ADR 0103](adr/0103-java-and-alloy.md))。
- mise は、`mise/mise.lock` (`macos-arm64` の分) に、入れたツールの版、ダウンロードの URL、`sha256` のハッシュを書き、入れるときにハッシュを確かめる。版は `latest` のままなので、ロックファイルは版を止めない。
  守れるのは、`github:` のツールの、すでにロックファイルにある版のファイルを後から差し替えられることである。
  npm のツール (`prh`、`typescript`) は、`mise/.mise/locks/<ツール>/<版>/` の `aube-lock.yaml` と `package.json` (npm の lock) の `integrity` で確かめ、合わなければ入れない。
  守れるのは、すでに npm の lock にある版のパッケージを、後から差し替えられることであり、依存のパッケージもそれぞれの `integrity` で確かめる。
  `mise install` は、`mise.lock` の `aube` の `digest` が食い違っても止まらず、書き直す。npm の lock が無いと、npm のツールの `mise install` は失敗する。
  新しい版 (初めて入れたときのハッシュを信じる) と、ghcup で入れる ghc と cabal は守れない。`go`、`node` などの言語のハッシュを確かめるかは、確かめていない。
  `mise install` と `bin/update-mise` はロックファイルと npm の lock を書き換えるので、変わったら `mise/mise.lock` と `mise/.mise/locks/` を一緒にコミットする ([ADR 0134](adr/0134-mise-lockfile-checksums.md)、[ADR 0136](adr/0136-mise-npm-lock-sidecars.md))。

### コマンド

| コマンド          | 内容                                                                                                                     |
| ----------------- | ------------------------------------------------------------------------------------------------------------------------ |
| `bin/sync-deps`   | `dependencies.md` を Claude (`claude -p`) に読ませ、`flake.nix`・`mise/config.toml`・`nix/pkgs/` を更新させる ([ADR 0013](adr/0013-generate-config-from-dependencies-with-claude.md))。生成の対象の外のファイルか生成の前の写しが変わっていれば止める。`--switch` は差分の全体を見せ、端末 (`SYNC_DEPS_TTY`、既定は `/dev/tty`) で `y` か `yes` と答えたときだけ適用する ([ADR 0133](adr/0133-sync-deps-confirm-before-switch.md))。`claude -p` は `--permission-mode dontAsk` と `--setting-sources user` で動き、書き換えられるのは `flake.nix`、`flake.lock`、`mise/config.toml`、`nix/` だけで、使えるコマンドは名前の検索、ビルド、`nix flake lock`、git と mise の読み取り、`git add -N nix/…`、formulae.brew.sh の WebFetch に絞る ([ADR 0140](adr/0140-sync-deps-narrow-claude-tools.md)) |
| `bin/update-nix`  | `flake.lock` と `nix/pkgs/sources.json` を最新にして適用する ([ADR 0012](adr/0012-remove-homebrew.md))。書き換える前に、自前パッケージの Homebrew の `url` が許す接頭辞で始まることと、GitHub のリリースなら asset の `digest` が `sha256` と一致することを確かめ、外れれば何も書かずに終了コード 1 で終わる。asset の `digest` が `null` なら警告して続け、その名前の asset が無いときと GitHub の API を読めないときは、何も書かずに終了コード 1 で終わる。更新の後に、実行の前の写しとの差分の全体を出し (差分が無ければ終了コード 0 で終わる)、ビルドし、端末 (`UPDATE_NIX_TTY`、既定は `/dev/tty`) で `y` か `yes` (大文字と小文字を区別しない) と答えたときだけ適用し、ほかは適用せずに終了コード 1 で終わる。`--no-switch` はビルドで止まる ([ADR 0139](adr/0139-update-nix-verify-sources.md)) |
| `bin/update-mise` | mise の言語とツールを最新にし、`mise lock` でロックファイルを更新して、`mise/mise.lock` と `mise/.mise` の変わったファイルを出す。mise 本体は Nix で更新する ([ADR 0012](adr/0012-remove-homebrew.md)、[ADR 0134](adr/0134-mise-lockfile-checksums.md)、[ADR 0136](adr/0136-mise-npm-lock-sidecars.md))                                                   |

## 設定ファイルの配置

home-manager が、リポジトリ内のファイルへのシンボリックリンク (`mkOutOfStoreSymlink`) を張る。
リポジトリを編集すると、`darwin-rebuild` をやり直さなくてもすぐに反映される。
設定は XDG の場所 (`~/.config/<ツール>/`) に置き、ホーム直下には `~/.zshenv` だけを置く ([ADR 0042](adr/0042-xdg-config-locations.md))。

| リンク先                                                                                      | リンク元                                           |
| --------------------------------------------------------------------------------------------- | -------------------------------------------------- |
| `~/.zshenv`、`~/.config/zsh/.zshrc`、`~/.config/zsh/.zshrc.mine` | `zsh/zshenv`、`zsh/zshrc`、`zsh/zshrc.mine` |
| `~/.config/git/config`、`~/.config/git/ignore` | `git/config`、`git/ignore` |
| `~/.config/tmux/tmux.conf` | `tmux/tmux.conf` |
| `~/.config/rubocop/config.yml` | `rubocop/config.yml` |
| `~/.claude/settings.json`                                                                     | `.claude/settings.json`                            |
| `~/.claude/CLAUDE.md`                                                                         | `.claude/CLAUDE.md`                                |
| `~/.claude/agents`                                                                            | `.claude/agents/` ([ADR 0111](adr/0111-claude-agents-in-dotfiles.md)) |
| `~/.codex/AGENTS.md` | `codex/AGENTS.md` (`.claude/CLAUDE.md` から Codex 向けに作る。[ADR 0114](adr/0114-codex-agents-md.md)) |
| `~/.codex/hooks.json` | `codex/hooks.json` ([ADR 0115](adr/0115-codex-adr-guard-hook.md)) |
| `~/.codex/agents` | `codex/agents/` ([ADR 0117](adr/0117-codex-model-roles.md)) |
| `~/.gemini/settings.json`、`~/.gemini/GEMINI.md`、`~/.gemini/agents` | `gemini/settings.json`、`gemini/GEMINI.md`、`gemini/agents/` ([ADR 0150](adr/0150-gemini-cli-config.md)、[ADR 0151](adr/0151-antigravity-config.md)、[ADR 0152](adr/0152-antigravity-model-tiers.md)) |
| `~/.gemini/config/hooks.json`、`~/.gemini/config/agents` | `antigravity/hooks.json`、`antigravity/agents/` ([ADR 0151](adr/0151-antigravity-config.md)、[ADR 0152](adr/0152-antigravity-model-tiers.md)) |
| `~/.claude/skills/<名前>`、`~/.agents/skills/<名前>` (`human-device`・`coding`・`wcag-2-2-aa`・`doc-writing`・`release`・`close-reading`・`adr`・`context-restore`・`roadmap`・`security-audit`・`conformance-audit`・`lean-dependencies`・`tla-plus`・`workspace-cleanup`) | `agents/skills/<名前>/` (Claude Code・Codex・Gemini CLI・Antigravity で共有する。ほかのスキルは管理しない。[ADR 0118](adr/0118-split-instructions-into-skills.md)、[ADR 0122](adr/0122-move-adr-rules-into-skill.md)、[ADR 0123](adr/0123-context-restore-skill.md)、[ADR 0125](adr/0125-roadmap-skill.md)、[ADR 0126](adr/0126-audit-skill.md)、[ADR 0147](adr/0147-lean-dependencies-skill.md)、[ADR 0148](adr/0148-lean-dependencies-at-scale.md)、[ADR 0149](adr/0149-workspace-cleanup-skill.md)、[ADR 0150](adr/0150-gemini-cli-config.md)、[ADR 0151](adr/0151-antigravity-config.md)、[ADR 0167](adr/0167-human-device-skill.md)、[ADR 0173](adr/0173-coding-skill-lsp-and-conventions.md)、[ADR 0177](adr/0177-wcag-2-2-aa-skill.md)) |
| `~/.config/nvim`、`~/.config/karabiner`                                                       | `nvim/`、`karabiner/`                              |
| `~/.config/gh/config.yml` | `gh/config.yml` (認証情報を持つ `hosts.yml` は管理しない。[ADR 0112](adr/0112-gh-config-in-dotfiles.md)) |
| `~/.config/bat/config`、`~/.config/ghostty/config`、`~/.config/mise/config.toml`、`~/.config/mise/mise.lock` | `bat/config`、`ghostty/config`、`mise/config.toml`、`mise/mise.lock` ([ADR 0134](adr/0134-mise-lockfile-checksums.md)) |
| `~/.cargo/config.toml` | `cargo/config.toml` (`[profile.dev]` の `debug = "line-tables-only"`、`[profile.dev.package."*"]` の `debug = 0`、`[cache]` の `auto-clean-frequency = "12 hours"`。[ADR 0153](adr/0153-cargo-target-clone-and-profile.md)) |
| `~/Library/Application Support/Code/User/` の `settings.json`・`keybindings.json`・`snippets` | `vscode/`                                          |
| `~/Library/Application Support/AquaSKK/keymap.conf`                                           | `skk/keymap.conf`                                  |
| `~/Library/Application Support/NablaSKK/` の `keymap.conf`・`kana-rule.conf`・`settings.conf`・`dictionaries.conf` | `nablaskk/` (ユーザーの辞書 `skk-jisyo` は管理しない。[ADR 0081](adr/0081-nablaskk-config-in-dotfiles.md)。NablaSKK の設定アプリで保存すると、リンクの先 (dotfiles の `nablaskk/`) のファイルが書き換わる。リンクのまま保つのは、NablaSKK の `docs/adr/0021-keep-symlinked-config-files.md` を入れた版から。[ADR 0086](adr/0086-nablaskk-keeps-config-links.md)) |

## zsh

- プラグインは Zinit で遅延読み込みする。`eval "$(… init)"` の結果はキャッシュし、git の情報を表示するプロンプトは
  自前の軽量な実装 (`zsh/lib/git-prompt.zsh`) を使う ([ADR 0011](adr/0011-speed-up-zsh-startup.md))。
- プロンプトの git の表示は `[ブランチ] ++!!` (`++` はステージした変更、`!!` はステージしていない変更)。メインでない worktree の中では
  `[ブランチ / worktree の名前] ++!!` にする。名前は worktree の最上位のディレクトリの名前 ([ADR 0069](adr/0069-git-prompt-worktree-name.md))。
- `~/.zshenv` で `ZDOTDIR` を `~/.config/zsh` にし、`.zshrc` はそこから読む ([ADR 0042](adr/0042-xdg-config-locations.md))。インストーラなどの `~/.zshrc` への追記は
  読まれないので、必要なものは `zsh/zshrc.mine` (`~/.config/zsh/.zshrc.mine` のリンク元。git で管理するので秘密は書かない。
  [ADR 0043](adr/0043-remove-vimbackup-and-zshrc-mine.md)) に書く。補完のキャッシュは `~/.cache/zsh/zcompdump` に置く。
- PATH 以外の環境変数 (`LANG`・`EDITOR`・`XDG_*`・`MISE_TRUSTED_CONFIG_PATHS`) は `~/.zshenv` で設定し、`zsh -c` などの非対話のシェルにも届ける。
  PATH は `~/.zshenv` では変えず、`zsh/exports.sh` (`.zshrc` から読む) で設定する ([ADR 0055](adr/0055-improvements-2026-10-13.md)。理由は [ADR 0010](adr/0010-fix-zsh-fzf-audit.md))。
- PATH の優先順位は、`~/.local/bin` → mise → `~/bin` → home-manager → Nix 本体 → システムの順 ([ADR 0023](adr/0023-fix-remaining-audit-items-2.md)、`~/.local/bin` の位置は [ADR 0164](adr/0164-local-bin-before-mise.md))。
  `~/.local/bin` は、プロンプトの前と `cd` の後に mise のディレクトリの直前へ戻す。direnv が足したものは `~/.local/bin` より前に残る ([ADR 0165](adr/0165-keep-local-bin-first-with-hooks.md))。
  `bin/` と、ghcup で入れたツールの `~/.ghcup/bin` は末尾に足す (`~/.ghcup/env` は PATH の先頭に入れるので読まない。[ADR 0050](adr/0050-ghc-cabal-via-ghcup.md))。
  bun でグローバルに入れたコマンドの置き場所 (`~/.cache/.bun/bin`。`bun pm bin -g`) も、あれば末尾に足す ([ADR 0071](adr/0071-bun-global-bin-path.md))。
- nix-daemon.sh は読み込まない (tmux の中で `NIX_PROFILES` が上書きされるのを防ぐ。[ADR 0020](adr/0020-stop-sourcing-nix-daemon-sh.md))。
- 履歴は `$XDG_STATE_HOME/zsh/history` に 50 万件まで保存する。先頭が空白のコマンドは残さない ([ADR 0023](adr/0023-fix-remaining-audit-items-2.md))。
- プラグイン (zinit で入れる zsh-completions・zsh-autosuggestions・fast-syntax-highlighting・fzf-tab) と zinit 本体は、コミットに固定する
  (2026-11-05 の上流の先頭。[ADR 0083](adr/0083-update-zsh-plugins-and-own-command-time.md))。zinit 本体は、固定のコミットでなければ起動のときに切り替わる。切り替えられないとき (clone の失敗を含む) は、zinit とプラグインを読み込まず、警告を出してプラグイン無しで起動する ([ADR 0142](adr/0142-plugin-managers-fail-closed.md))。
  プラグインの `ver` は clone するときにだけ効くので、上げたときは、今のクローン (`~/.local/share/zinit/plugins/<名前>`) で `git checkout <コミット>` する。
- 3 秒以上かかったコマンドの後に、`Time: 0h:00m:05s` の形で所要時間を出す (端末のときだけ。`zsh/lib/command-time.zsh`。
  zsh-command-time の既定の動きを書き直したもの。[ADR 0083](adr/0083-update-zsh-plugins-and-own-command-time.md))。
- 補完は、小文字の入力を大文字にも一致させる ([ADR 0034](adr/0034-small-conveniences-zsh-fzf-nvim.md))。`Tab` の補完候補は fzf-tab で絞り込み、`cd` の補完では
  候補のディレクトリの中身をプレビューする ([ADR 0037](adr/0037-fzf-tab-flash-treesitter-context-trouble.md)。fzf 本体の `**<Tab>` は使わない)。
  zsh の補完の一覧での選択は使わず (`menu no`)、候補はグループの見出し (`[%d]`) 付きで fzf-tab に渡す ([ADR 0055](adr/0055-improvements-2026-10-13.md))。
- 補完の候補には `.` で始まるファイル・ディレクトリも出す。`.git` と、git が無視するもの (`.gitignore` などで除外したもの) は
  候補から外す (ほかに候補が無いときは出る。[ADR 0038](adr/0038-search-hidden-files.md))。
- eza と bat の短いエイリアス ([ADR 0035](adr/0035-eza-and-bat-aliases.md), [0053](adr/0053-bat-manpager-and-eza-options.md), [0057](adr/0057-remaining-improvements-2.md)): `e` (`eza --icons=auto --group-directories-first --hyperlink`)、`el` (`e -l --git`)、
  `ea` (`e -a`)、`ela` (`e -la --git`)、`et` (`e --tree --git-ignore`)、`b` (`bat`)。アイコンは端末に出すときだけ付き、詳細表示には git の状態の列が出る。
  ファイル名は端末のリンクになり、Ghostty では `Cmd` を押しながらクリックすると開ける。ツリーには `.gitignore` で除外したものを出さない。
- bat-extras の `batgrep` (ripgrep の結果を bat で出す) と `batdiff` (git の差分を bat で出す) を入れる ([ADR 0057](adr/0057-remaining-improvements-2.md))。
- bat は、拡張子・ファイル名で言語が決まらない設定ファイルにも色を付ける (`bat/config` の `--map-syntax`。[ADR 0059](adr/0059-bat-map-syntax-and-nvim-options.md))。
  dotfiles の中の `git/config`・`git/ignore` は git の設定、`.zshrc.mine` は bash。bat に言語が無い Ghostty の設定は INI、`tmux.conf` は bash で代える。
- bat のページャーは `less -R --file-size -M` で、下に表示している行の範囲と全体の何 % かを出す ([ADR 0067](adr/0067-bat-pager-position-percent.md))。
  下の行は灰の背景、検索で一致した所は黄の背景、エラーは桃の背景で、端末のテーマの 16 色で描く (`--use-color -DPwK -DSky -DEkr`。[ADR 0068](adr/0068-bat-pager-colors.md))。
- `man` のページは bat で色付きで表示する (`MANPAGER`。[ADR 0053](adr/0053-bat-manpager-and-eza-options.md))。
- fzf のファイル検索は fd を使い ([ADR 0002](adr/0002-fzf-file-search-with-fd.md))、`Ctrl-P` では bat でファイルの先頭をプレビューする ([ADR 0034](adr/0034-small-conveniences-zsh-fzf-nvim.md), [0036](adr/0036-tmux-window-switcher-on-ctrl-t.md))。主なキー割り当て:

| キー     | 内容                               |
| -------- | ---------------------------------- |
| `Ctrl-P` | ファイルを検索して入力行に挿入する |
| `Ctrl-G` | リポジトリを選んで移動する         |
| `Ctrl-B` | git のブランチを選んで切り替える   |
| `Ctrl-F` | `git status` の項目を選ぶ          |
| `Ctrl-K` | プロセスを選んで終了させる         |
| `Ctrl-E` | 今のリポジトリの git の worktree を選んで移動する。`Ctrl-O` から選ぶと入力行に `cd` を足す ([ADR 0070](adr/0070-fzf-worktree-switcher.md)) |
| `Ctrl-R` | 履歴を検索する (fzf 本体)。選んでいるコマンドの全体を下に bat で色付きで出し、`Ctrl-O` で表示を切り替える ([ADR 0057](adr/0057-remaining-improvements-2.md)) |
| `Ctrl-O` | `zsh/fzf.sh` の fzf のコマンド (`__` 付きの関数) を、キーと説明つきの一覧から選んで実行する ([ADR 0031](adr/0031-command-finder-key-and-rust-tools-via-mise.md), [0033](adr/0033-fzf-tmux-window-switcher.md)) |
| `Ctrl-T` | tmux の全セッションのウィンドウを選んで切り替える (tmux の割り当て。下の tmux の節。[ADR 0033](adr/0033-fzf-tmux-window-switcher.md), [0036](adr/0036-tmux-window-switcher-on-ctrl-t.md), [0052](adr/0052-tmux-window-switcher-in-tmux.md))。fzf 本体の `Ctrl-T` (ファイルの選択) は `Ctrl-P` で使う |
| `v` (ノーマルモード)・`Ctrl-X Ctrl-E` | 入力中のコマンドを nvim で編集する ([ADR 0034](adr/0034-small-conveniences-zsh-fzf-nvim.md)) |

- fzf のコマンドは、`git branch`・`docker images` などの表示用の出力を加工せず、`git for-each-ref`・`docker image ls --format` など
  形の決まった出力から一覧を作る。ブランチの一覧からは `<リモート>/HEAD` だけを除く。fzf は共通の処理 (`_fzf_run`) から呼ぶ
  ([ADR 0079](adr/0079-fix-command-audit-2026-11-04.md))。

## nvim

- プラグインは lazy.nvim で入れ、`nvim/lazy-lock.json` でコミットに固定する。lazy.nvim 本体は、一時的な名前 (`lazy.nvim.staging`) で clone して `lazy-lock.json` の `lazy.nvim` のコミットに切り替え、切り替えられたときだけ本来の場所に移す。切り替えられないときは、理由を出して止まる (キーを押すと終了コード 1。[ADR 0142](adr/0142-plugin-managers-fail-closed.md))。mason で入れるツールの版は固定しない。
- カラースキームは monokai-pro.nvim の `classic` フィルタ ([ADR 0009](adr/0009-fix-git-tmux-nvim-audit.md))。
- 不可視文字を表示する ([ADR 0028](adr/0028-nvim-show-invisible-characters.md))。タブ (`>-`)、行末の空白 (`_`)、ノーブレークスペース (`+`)、すべての半角スペース (`·`)、
  改行 (`↲`) は記号で、全角スペースは背景色で示す。色は緑 `#76b98e` (灰色の本文・コメントと色味で区別でき、文字列の黄緑より暗い。[ADR 0028](adr/0028-nvim-show-invisible-characters.md) の色の値の調整)。
- 選択範囲 (`Visual`) の背景色は、テーマの既定 (約 `#3e3f38`) では見分けにくいため `#55564e` に上書きしている ([ADR 0026](adr/0026-nvim-visual-selection-color.md))。
- カーソルの上下に常に 8 行を残す (`scrolloff`)。記号の列は常に出し、記号の出入りで本文がずれないようにする (`signcolumn = "yes"`)。
  `:s` の置き換えの結果は、画面外の行も含めて下の分割に出す (`inccommand = "split"`。[ADR 0059](adr/0059-bat-map-syntax-and-nvim-options.md))。
- nvim を閉じた後も undo できる (`undofile`)。ヤンクした範囲を一瞬光らせ、ファイルは前回のカーソル位置から開く
  (git のコミットメッセージなどを除く。[ADR 0034](adr/0034-small-conveniences-zsh-fzf-nvim.md))。
- 移動・表示の補助 ([ADR 0037](adr/0037-fzf-tab-flash-treesitter-context-trouble.md)):
  - flash.nvim: `s` で入力した文字の位置へ移動、`S` で構文の単位で範囲を選ぶ (既定の `s`・`S` の置き換えは `cl`・`cc` を使う)。
    オペレータ待ちの `r` は離れた場所への操作、`R` は構文の単位での検索。`/` の検索中の `Ctrl-S` でラベルの表示を切り替える。
  - nvim-treesitter-context: 今いる関数・クラスの先頭行を画面上部に固定表示する (最大 3 行)。
  - trouble.nvim: `<Leader>xx` で全体の診断、`<Leader>xX` で今のバッファの診断、`<Leader>xq` で quickfix リストを開閉する。
- which-key のキーの一覧のアイコンには mini.icons を使う ([ADR 0039](adr/0039-fix-nvim-checkhealth.md))。
- 括弧は、深さごとに色を変える (rainbow-delimiters.nvim。色は monokai-pro のもの)。カーソルのある範囲のインデントの線は、
  その範囲を囲む括弧と同じ色で描く (indent-blankline.nvim。[ADR 0087](adr/0087-nvim-rainbow-colors-and-indent-scope.md))。
- `<Leader>t` で新しいタブを開く (`T` は flash.nvim の後方への文字の移動。[ADR 0045](adr/0045-fix-audit-failures-and-risks.md))。
- `;` と `:` を入れ替える。Shift 無しの `;` でコマンドラインに入り、`:` で `f`・`t` を繰り返す ([ADR 0089](adr/0089-nvim-restore-semicolon-and-colon.md) で入れ替えをやめたが、[ADR 0090](adr/0090-nvim-swap-semicolon-and-colon-again.md) で戻した)。
- LSP は mason で入れたサーバーを有効にする。rubocop・stylua は LSP にせず、診断は nvim-lint、整形は conform で行う
  (Lua の整形は stylua。[ADR 0045](adr/0045-fix-audit-failures-and-risks.md))。`<Leader>fmt` も保存時と同じく conform で整形する
  (conform に整形の道具が無ければ LSP で整形する。[ADR 0055](adr/0055-improvements-2026-10-13.md))。
- Golem の LSP (`golem lsp`、`~/.local/bin/golem`) は mason の外で有効にする。`.gm` をファイルタイプ `golem` とし、`.gm` と、
  `manifest.toml` のあるフォルダの TOML (`style.toml`・`preflight.toml`) で起動する ([ADR 0092](adr/0092-nvim-golem-lsp.md))。
  Golem の関数を書く言語 Emet の `.emet` もファイルタイプ `emet` とし、同じ LSP で扱う ([ADR 0100](adr/0100-nvim-hpeg-golem-emet-highlight-and-emet-lsp.md))。
- peg-hs の LSP サーバー (`peg-hs lsp`。mise で入れる) も mason の外で有効にする。`.hpeg` をファイルタイプ `hpeg` とし、`.hpeg` で起動する。
  `.hpeg` のフォーマットは、保存のときと `<Leader>fmt` で、この LSP サーバーが行う ([ADR 0099](adr/0099-nvim-peg-hs-lsp.md))。
- Alloy の LSP サーバー (`alloy6 lsp`。Nix で入れる) も mason の外で有効にする。`.als` をファイルタイプ `alloy` とし、nvim-lspconfig の `alloy_ls` の
  コマンドを `alloy6` に変える。diagnostics は保存したときに出る ([ADR 0104](adr/0104-nvim-alloy-lsp.md))。
- `.hpeg`・`.gm`・`.emet` は、tree-sitter の文法 `hpeg` (peg-hs の `editors/tree-sitter-hpeg`)・`golem`・`emet` (Golem の `tools/editors/` の下) で色付けする。
  nvim-treesitter の一覧に無いので、`User TSUpdate` で GitHub のリポジトリのサブディレクトリを登録し、`main` の先頭を入れる (`:TSUpdate` のたびに入れ直す)。
  `.hpeg` の中の Haskell の断片は、`haskell` の文法で色付けする。LSP が付いた後は、LSP の semantic tokens の色が上に重なる
  ([ADR 0100](adr/0100-nvim-hpeg-golem-emet-highlight-and-emet-lsp.md))。
- `.als` は、`vincentlu/tree-sitter-alloy` の文法 `alloy` で色付けする。自分のリポジトリでない文法なので、`revision` でコミットを固定して入れる
  (上げるときは差分を読んで書きかえる。[ADR 0106](adr/0106-nvim-alloy-highlight.md))。
  文法に `indents.scm` が無いので、`nvim/queries/alloy/indents.scm` を書き、`{ ... }` の中を 1 段下げ、`}` の行を戻す ([ADR 0107](adr/0107-nvim-alloy-indent.md))。
  シグネチャの制約 (`sig A { ... } { ... }` の後ろ) も 1 段にし、行の終わりの `|` (`all x: A |`・`let y = A |`) の次の行を 1 段下げる ([ADR 0108](adr/0108-nvim-alloy-indent-sig-facts-and-bar.md))。
  `and`・`or`・`=>`・`<=>`・`until` などで終わる行の次も 1 段下げ、`else` の行は `=>` の行に戻す ([ADR 0109](adr/0109-nvim-alloy-indent-after-operators.md))。
- Markdown は、保存のとき (自動保存を含む) には整形せず、`<Leader>fmt` でだけ prettier で整形する (prettier が表全体の列をそろえ、
  関係の無い行が差分に入るため)。TSX・JSX も、TypeScript・JavaScript と同じく prettier で整形し、eslint_d で検査する
  ([ADR 0082](adr/0082-nvim-markdown-autosave-format-and-tsx.md))。
- 診断のメッセージは行の右に出し、重いものを優先して並べる (`virtual_text`・`severity_sort`。[ADR 0055](adr/0055-improvements-2026-10-13.md))。
- LSP の hover・定義・参照・名前の変更・コードアクション・診断への移動は、lspsaga.nvim (設定は既定のまま) の枠付きの浮動ウィンドウで行う。
  キーは `<Leader>g` (hover)・`<Leader>df` (定義のプレビュー。`<C-o>` で開く)・`<Leader>rf` (参照と実装の一覧)・`<Leader>rn` (名前の変更)・
  `<Leader>ca` (コードアクション)・`[d`・`]d` (前・次の診断へ移って内容を出す)。winbar に今いる関数などの位置を、
  コードアクションがある行に 💡 を出す ([ADR 0097](adr/0097-nvim-lspsaga-instead-of-adr-0096.md)。[ADR 0096](adr/0096-nvim-lsp-display-borders-lines-fidget.md) の枠・診断の行・fidget.nvim は置き換えた)。
  ノーマルモードでカーソルを 1 秒止めると (`updatetime = 1000`)、その行の診断を lspsaga の浮動ウィンドウで出す
  (`Lspsaga show_line_diagnostics ++unfocus`。カーソルは移らず、動かすと閉じる。ファイルのバッファだけ)。LSP の付いていないバッファでも出せるよう、
  lspsaga は `:Lspsaga` を使ったときにも読み込む ([ADR 0098](adr/0098-nvim-show-line-diagnostics-on-cursorhold.md))。
- ターミナル (toggleterm・`:terminal`) のバッファでは、ノーマルモード (スクロールした後など) でも `Ctrl-E` をシェルに渡す
  (入力モードに戻ってから送る。全体の `<C-e>` は winresizer。[ADR 0073](adr/0073-nvim-terminal-ctrl-e.md))。
- Telescope のファイル検索 (`<Leader><Leader>`・`<Leader>ff`) と文字列の検索 (`<Leader>fg`) は、`.` で始まるファイルも対象にする。
  `.gitignore` に従い、`.git` の中は除く (zsh の `Ctrl-P` と同じ。[ADR 0038](adr/0038-search-hidden-files.md))。

## Ghostty

- 終了時の確認を出さず、最後のウィンドウを閉じたら終了する。
- `Cmd+Q` は、2 回続けて押したときだけ終了する (`keybind = super+q>super+q=quit`)。1 回目の後にほかのキーを押すと取り消され、そのキーは入力される
  ([ADR 0095](adr/0095-ghostty-quit-with-double-cmd-q.md))。
- `Cmd+P` は Kitty のキーの形式 (`CSI 112;9u`) で送り、nvim の `<D-p>` (コマンドパレット) で受ける。`Ctrl+J` は送らない。
- Option キーは Alt として送らない (Ghostty の既定。[ADR 0047](adr/0047-ghostty-option-as-alt-removed.md))。左の Option は Karabiner-Elements で Escape に置き換えているので、
  左の Option (= Escape) に続けて素早くキーを押すと `Alt-c` などと同じ入力になる (zsh は vi モードなので、`KEYTIMEOUT` の 0.4 秒より
  遅いとノーマルモードに入る)。右の Option では特殊な文字を入力する。
- Ghostty の中で Esc を押すと (Esc キー・`Ctrl-[`・左の Option・右の Command)、Karabiner-Elements が Esc に続けて F19 を送り、NablaSKK を英数モードにする。
  NablaSKK は、F19 を、キーマップ (`nablaskk/keymap.conf`) で `SwitchToAsciiIfIdle` (入力中でなければ英数モードにし、入力中は何もしない) に割り当てている
  ([ADR 0080](adr/0080-escape-to-eisu-in-ghostty.md)、[ADR 0093](adr/0093-escape-sends-f19-for-nablaskk-ascii.md)、[ADR 0102](adr/0102-nablaskk-f19-switch-to-ascii-if-idle.md))。
  入力中の Esc は NablaSKK が取り消しに使い (▼ は ▽ に戻り、▽ は読みを消す)、続く F19 では読みを確定しない。`l` は今までどおり `SwitchToAscii` (▽ の読みを確定して英数モード)。
  英数キーは macOS が入力ソースの切り替え (ことえり の英字) に使い、NablaSKK に届かないので使わない。NablaSKK が英数モードのときは、F19 はアプリに届く。
- 自動更新はしない (Nix で入れていて、`bin/update-nix` で上げる。[ADR 0044](adr/0044-ghostty-conveniences.md))。
- 配色は nvim と揃えて `Monokai Classic`。`Cmd+\` で、どのアプリからでも画面の上から端末 (quick terminal) を出し入れする。
  終了したときのウィンドウ・タブの配置を、次の起動で戻す。ウィンドウの余白は上下左右で均等にする ([ADR 0044](adr/0044-ghostty-conveniences.md))。
- フォントは指定しない (英数字は Ghostty に組み込みの JetBrains Mono)。日本語の文字 (和文の記号・ひらがな・カタカナ・漢字・
  全角の英数字) は、等幅のゴシック体の BIZ UDゴシックで表示する (`font-codepoint-map`。[ADR 0048](adr/0048-ghostty-japanese-font.md))。
- 合字 (リガチャ) は使わず、`<-`・`->`・`!=` などを 1 文字ずつ表示する (`font-feature` で `calt`・`liga`・`dlig` を無効。[ADR 0049](adr/0049-ghostty-disable-ligatures.md))。
- ファイルのパス (`./foo`・`docs/adr/….md` などの相対パスを含む) を Cmd+クリックで開く。相対パスは、シェルが OSC 7 で知らせた今のディレクトリを元に開く。
  tmux の中では、zsh がプロンプトの前と `cd` の後に、今のディレクトリを tmux の passthrough で包んで Ghostty に送る (`zsh/lib/tmux-osc7.zsh`)。
  `rg`・`fd` (エイリアス)・`e` (eza) は、パスを絶対パスの端末のリンク (OSC 8) で出す (`ripgrep/config`。端末に出すときだけ)。
  行番号の付いたパス (`foo.md:12`) は開けない ([ADR 0085](adr/0085-open-relative-paths-in-ghostty-through-tmux.md))。

## tmux

- プレフィックスは `Ctrl-Q` (既定の `Ctrl-B` の割り当ては外す。[ADR 0055](adr/0055-improvements-2026-10-13.md))。プラグインマネージャー (TPM) は使わない ([ADR 0029](adr/0029-tmux-without-tpm.md))。
  - ステータスラインは tmux-nova で組み立てる。Nix (`pkgs.tmuxPlugins.tmux-nova`) で入れ、
    `~/.config/tmux/plugins/tmux-nova` にリンクして `tmux.conf` から読み込む。バージョンは `flake.lock` で固定される。
  - tmux-sensible・tmux-yank は使わず、必要な設定と割り当てを `tmux.conf` に書いている。
- コピーモード (vi) の `y` とマウスでの選択はクリップボードへ、`Y` は入力欄へ貼り付ける。
  `prefix + y` はシェルの入力行を、`prefix + Y` はペインのカレントディレクトリのパスをクリップボードへコピーする
  (`prefix + y` は zsh の vi モードが前提)。
- スクロールバックは 200 万行。
- 表示中のペインのプログラムが送る端末への制御 (画像の表示など) は、tmux を通さずに Ghostty に通す (`allow-passthrough on`。[ADR 0054](adr/0054-tmux-allow-passthrough.md))。
- tmux のソケットは `/tmp` ではなく `~/.local/run/tmux-<uid>/` に置く (`zsh/zshenv` の `TMUX_TMPDIR`)。`/tmp` のソケットが消えて別のサーバーが同じ場所に
  起動し、今のサーバーの中の `tmux` がそちらにつながるのを防ぐ。`Ctrl-T` のウィンドウの切り替えは、`TMUX` のサーバーと違うサーバーにつながったら、
  一覧を出さずに知らせる ([ADR 0076](adr/0076-tmux-socket-outside-tmp.md))。
- ペインのプログラムが出す端末のリンク (OSC 8) を Ghostty に渡す (`terminal-features` の `hyperlinks`。[ADR 0057](adr/0057-remaining-improvements-2.md))。
- `Shift+Enter` などの修飾キーの組み合わせを、ペインのプログラムに渡す (`extended-keys on`。[ADR 0055](adr/0055-improvements-2026-10-13.md))。
- `Ctrl-T` (prefix 無し) で、ポップアップの中で全セッションのウィンドウを fzf で選んで切り替える (`tmux/scripts/window-switcher`)。
  一覧には今いるウィンドウに `*` を付け、プレビューにそのウィンドウの画面を出す。tmux が先に受け取るので、zsh・nvim のどちらでも効く
  (nvim の `Ctrl-T` は使えない。[ADR 0052](adr/0052-tmux-window-switcher-in-tmux.md))。
- tmux 3.8 の組み込みの色のテーマは使わず (`theme terminal`)、ポップアップ・メニュー・モードの色を端末の色にする。端末が明るいテーマと知らせても、
  ポップアップの背景が灰色にならない ([ADR 0101](adr/0101-tmux-theme-terminal.md))。
- ステータスラインのウィンドウ名には、実行中のプロセス名ではなくディレクトリ名を出す ([ADR 0007](adr/0007-tmux-status-directory-name.md))。
- Ghostty のタイトルは tmux が設定し、選んでいるペインのディレクトリ名とコマンド名を `dotfiles: nvim` の形で出す
  (`set-titles on`・`set-titles-string`。プロセスの実行中もディレクトリ名を出す。[ADR 0088](adr/0088-tmux-sets-ghostty-title.md))。
- ウィンドウ名・Ghostty のタイトル・`Ctrl-T` の一覧・新しいウィンドウとペインのディレクトリ・`prefix Y` は、`@cwd`・`@cwd-name` (`#{E:@cwd}`) でペインのディレクトリを読む。
  パイプラインの実行中は、先頭のコマンドが終わると `#{pane_current_path}` が空になるので、zsh が tmux に OSC 7 で知らせたディレクトリ (`#{pane_path}`) を使う。
  そのときのコマンド名は `zsh` になる ([ADR 0110](adr/0110-tmux-directory-name-while-pipeline-runs.md))。

## git

- 主な設定 (`git/config`): コミットのメッセージを書く画面に差分を出す (`commit.verbose`)。`git branch` は最近更新した順に並べ (`branch.sort`)、
  一覧は端末の幅に合わせて複数列で出す (`column.ui`)。`rebase -i` で `fixup!`・`squash!` のコミットを自動で並べる (`rebase.autoSquash`)。
  `git push` で注釈付きのタグも送る (`push.followTags`。[ADR 0055](adr/0055-improvements-2026-10-13.md))。
- fetch・clone・push で受け取るオブジェクトを検査する (`transfer.fsckObjects`。[ADR 0058](adr/0058-git-fsck-and-vscode-cleanup.md))。
- `git mergetool` はファイルごとの確認を出さない (`difftool` と同じ)。同じ働きのエイリアスは 1 つにまとめた (`lg`・`cia` を残す。[ADR 0057](adr/0057-remaining-improvements-2.md))。
- エイリアスの `co`・`cob` は `git switch`・`git switch -c`。`delete-merged-branches` は、マージ済みのブランチのうち、今のブランチ・
  ほかの worktree で使っているブランチ・`main`・`master`・`develop` を除いて消す (`git branch --format` で取る。[ADR 0079](adr/0079-fix-command-audit-2026-11-04.md))。

## Claude Code

- 全リポジトリ共通のサブエージェントは `.claude/agents/` に置き、モデルを固定する: `tier1` (Fable。厳密な監査、高難度精読、複雑設計、難題調査、指示者が Fable または tier1 を明示して頼んだ作業)・
  `tier2` (Opus。外部リポジトリや長いログの読解、標準調査、標準精読、設計、コードとテストの実装、リリースノート作成)・`tier3` (Haiku。テスト、lint、ベンチマーク、プロファイラ実行と集計、検索、状態採取、CI の確認)。推論の強さ (`effort`) は明示的な指定が無い限り各モデルの既定値を使う ([ADR 0168](adr/0168-define-human-and-agent-tier-devices.md))。
  既定のモデルは Opus で、使い分けは `.claude/CLAUDE.md` の「モデルの使い分け」に書く ([ADR 0111](adr/0111-claude-agents-in-dotfiles.md))。
  サブエージェントは答えと根拠だけを返し、メインのエージェントは、判断が要るときと重要な進捗のときだけ指示者に報告する ([ADR 0145](adr/0145-terse-subagent-reports.md))。
- メンテナーの設定は `.claude/settings.json`、全リポジトリ共通の指示は `.claude/CLAUDE.md`。
- 指示の文 (`.claude/CLAUDE.md`、`codex/AGENTS.md`、スキル、エージェントの定義) は、エージェントに作業を頼んで報告を受ける人を「指示者」、リポジトリの決まりを決めて手作業の確かめや設定を受け持つ人を「メンテナー」と呼び分ける ([ADR 0146](adr/0146-requester-and-maintainer-terms.md))。
  また、共通指示の「原則」に `tier0`（指示者とメンテナー、[ADR 0174](adr/0174-rename-human-device-to-tier0.md)）、および三種のエージェントティア (`tier1`、`tier2`、`tier3`) の定義と用途 ([ADR 0168](adr/0168-define-human-and-agent-tier-devices.md))、下位ティア優先・段階的エスカレーション・非ブロッキングのルーティング基準 ([ADR 0169](adr/0169-device-routing-and-escalation.md)) を置く。リモートへの push、ブランチのマージ、タグ作成、および Issue や PR の公開投稿はどのデバイスで実行してもよい。「Git運用方針」では、エージェントが worktree を作成する場所を、`tett23` 管理のリポジトリでは `.worktrees/<名前>`、外部リポジトリでは `ghq get` で取得した上で `/private/tmp/` 配下に統一している ([ADR 0172](adr/0172-unify-ai-worktree-location.md))。
  `lua-lsp` は、メモリをリークするので、直るまで無効にしている (`enabledPlugins` で `false`。[ADR 0137](adr/0137-disable-lua-lsp-plugin-for-now.md))。ほかのプラグインは有効にしない。`example-skills` は使わないスキルが多いので外した ([ADR 0116](adr/0116-remove-example-skills-plugin.md))。
- 成功した Bash のコマンドの出力は、10000 文字まで文脈に受け取る (`.claude/settings.json` の `bashOutputMaxChars`)。超えた出力はファイルに保存され、先頭の 2000 文字までのプレビューとパスを受け取る。
  読み戻せる範囲も 10000 文字になる ([ADR 0119](adr/0119-claude-bash-output-limit.md))。
- `human-device` ([ADR 0167](adr/0167-human-device-skill.md))、`coding` ([ADR 0173](adr/0173-coding-skill-lsp-and-conventions.md))、文書の書き方 (`doc-writing`)、タグとリリース (`release`。リリースノートは `tier2` が書く)、精読 (`close-reading`) は、全リポジトリ共通の指示から分けたスキルで、`agents/skills/` に置き、Claude Code と Codex で共有する。
  `human-device` は非同期・低速デバイス前提で推測して進め、確認を省き、手作業を迂回して問いを一度にまとめる手順を示し、指示者やメンテナーの確認・手作業を求める手順を持つ各スキルから参照する ([ADR 0167](adr/0167-human-device-skill.md))。
  `coding` はシンボルや型確認での LSP 優先と文字列・設定での `rg` 併用、および共通指示から移した実装方針とスクリプト規約（Simple Made Easy、テスト先行、依存、Rust・TypeScript・Python・`sed`/`awk`/`make`・`find`/`grep`）をまとめる ([ADR 0173](adr/0173-coding-skill-lsp-and-conventions.md))。
  `wcag-2-2-aa` は WCAG 2.2 AA 基準の定量化と `docs/budgets.md` への追記手順を定め、毎回の CI には入れず手動指示時に違反を検出して `docs/research/` へ報告する ([ADR 0177](adr/0177-wcag-2-2-aa-skill.md))。
  Codex、Claude Code、Gemini CLI の共通指示には、いつも守る決まりと、スキルの使う場面および作業前に必要な要点を載せる ([ADR 0118](adr/0118-split-instructions-into-skills.md)、[ADR 0127](adr/0127-skills-table-in-shared-instructions.md))。
  `adr` と `lean-dependencies` の `SKILL.md` には作業に共通する決まりと参照先を置き、用途ごとの手順は各スキルの `references/` に置く。調査の資料集めは差分やログの該当箇所から始め、精読では決めた範囲を通読する ([ADR 0156](adr/0156-load-skill-details-on-demand.md))。
- ADR の決まり (採択の記録、修正と破棄、adr-guard の入れ方、置き場所と名前、テンプレート、不変条件、精読、未実装の ADR の実装) は `adr` スキルに置く。
  提案中の ADR は、リポジトリごとに一つの `adr-proposals` worktree（`tett23` 管理のリポジトリでは `.worktrees/adr-proposals`）にまとめ、削除しない ([ADR 0178](adr/0178-adr-proposals-worktree-name.md))。
  ADR の作成と実装は、指示者の指定がなければサブエージェントで行う ([ADR 0170](adr/0170-default-subagents-for-adr-tasks.md))。
  一括実装では `adr-guard unimplemented --status` と `adr-guard deps --unimplemented --order` (`depends` 構文、基準ディレクトリ横断の `--recursive`、絞り込みの `--scope`、`context`、`trace`、`fix`、`check-status`、`check-numbers`、`renumber`、`--ai`、`help <subcommand>` を含む。[ADR 0171](adr/0171-update-adr-skill-for-adr-guard-017.md)) で候補と依存順を確かめ、対象の本文と判断に必要な関連 ADR を読む。親エージェントは判断の根拠を渡し、実装担当が担当範囲のソースとテストを調べる。長いテストログは作業用ファイルに保存し、診断に必要な範囲から読み、完了時には統合した状態で必要な検査を行う ([ADR 0157](adr/0157-scope-context-during-adr-implementation.md))。
  リポジトリの初期化と既存 CI における文書だけの変更の判定手順は [docs-ci スキル](../agents/skills/docs-ci/SKILL.md) に置く。
  一次資料の取得、参考文献の扱い、一般調査・監査・性能調査の記録に使うテンプレートは [research スキル](../agents/skills/research/SKILL.md) に置く。
  不変条件は `I1`、受けいれ条件は `A1` と番号を振り、テストの名前の先頭に `ADR NNNN I1: ` (識別子では `adr<NNNN>_i<番号>_…`) を置く。空白とハイフンを使えない名前では `_` を使う ([ADR 0124](adr/0124-invariant-and-test-naming.md))。
  共通の指示には、実装の前に ADR を作ること、コミットした ADR はステータスの行を除いて変えないこと、レビューまでコミットしないこと、スキルの表の `adr` の行、チャットでの ADR の表記だけを残す ([ADR 0122](adr/0122-move-adr-rules-into-skill.md))。
- ロードマップ (`docs/roadmap.md`) の書き方は `roadmap` スキルに置く。まだ無いものだけを書き、実装を終えた項目は消して仕様書に書く ([ADR 0125](adr/0125-roadmap-skill.md))。
- `workspace-cleanup` スキルは、使い終わった worktree と Rust のビルド成果物の片付け方を示す。macOS のユーザー LaunchAgent (`com.tett23.workspace-cleanup`) は `flake.nix` の `launchd.agents.workspace-cleanup` で管理され、`bootstrap.sh` (`darwin-rebuild switch`) で自動登録されて毎日 4 時 30 分に `bin/workspace-cleanup --apply` を実行する (`worktree-cleaner` は `install.sh` が未導入時に `~/.local/bin` へ入れる)。最後に取得したリモート追跡ブランチに統合済みで Git の操作から 3 日が経過した worktree と、checkout の直下にあり 3 日間更新されていない Cargo のキャッシュを対象とする。プロセスが使っている checkout は保持する ([ADR 0149](adr/0149-workspace-cleanup-skill.md)、[ADR 0154](adr/0154-setup-workspace-cleanup.md))。
  認証済みの `gh` があれば、条件を満たし得る worktree があるリポジトリだけで既定ブランチのリモート追跡参照を取得し、マージ済み PR を照合する。パスまたはブランチ名が ADR 用や提案用であることを示す worktree（`adr-proposals` を含む。[ADR 0178](adr/0178-adr-proposals-worktree-name.md)）は、自動削除の対象から外し、手動でも削除しない ([ADR 0162](adr/0162-clean-up-merged-pr-worktrees.md))。
- `bin/tmp-cleanup` は `/private/tmp` (または指定ディレクトリ) のうち 3 日 (`--min-days` で変更可) 以上更新されていない自分所有の通常ファイルとディレクトリを片付ける (`--apply` なしはプレビューのみ)。macOS のユーザー LaunchAgent (`com.tett23.tmp-cleanup`) は `flake.nix` の `launchd.agents.tmp-cleanup` で管理され、毎日 4 時 45 分に `bin/tmp-cleanup --apply /private/tmp` を実行する。シンボリックリンク、ソケット、名前付きパイプ、他ユーザー所有の項目、または `lsof` でプロセスが使用中の項目は保持する ([ADR 0155](adr/0155-tmp-cleanup.md))。
- `docs/` の標準の構成 (`adr/`、`specifications.md`、`roadmap.md`、`budgets.md`、`glossary.md`、`research/`、`audits/`、`benchmarks/`) と、モノレポのモジュールごとの構成を、共通の指示の「docs/ の構成」に書く。
  標準の構成の `docs/` の中だけの変更では CI のビルドとテストを省き、`docs/budgets.md` の変更では予算の確かめを省かない ([ADR 0129](adr/0129-standard-docs-layout.md))。
- 監査は、セキュリティの `security-audit` と、ADR 違反と予算違反の `conformance-audit` のスキルで、`tier1` に任せて行う。指摘は変えずに、`docs/audits/` があるか指示者が求めたときは記録し、ほかはチャットで返す。
  予算は ADR の受けいれ条件と `docs/budgets.md` の両方に書き、食い違うときは ADR を正とする ([ADR 0126](adr/0126-audit-skill.md))。
  `tier1` の「変えない」は設定で強制できないので、任せる側が、監査の前後で `git status`、`HEAD`、stash、差分と追跡していないファイルのハッシュを比べ、変わっていれば指示者に知らせる。Codex では `codex --sandbox read-only` のセッションから任せる ([ADR 0143](adr/0143-auditor-read-only-checks.md))。
- `bin/budget-check` は、予算の一覧の予算を CI で計測して確かめ、違反を予算ごとに一つの issue (ラベル `budget-violation`) にまとめる。
  同じ予算の issue には、前の記録が無いとき、満たした後にまた違反したとき、前の違反より悪いときだけコメントを足し、満たしたときは一度だけ知らせる (issue は閉じない)。
  使い方は `bin/budget-check [--dry-run] [--fail-on-violation] [予算の一覧のパス]` で、終了コードは、一覧が読めないかエラーの予算があれば 1、エラーが無く違反があり `--fail-on-violation` なら 2、ほかは 0。
  各リポジトリの CI は、dotfiles をコミットに固定して取得して動かす ([ADR 0128](adr/0128-budget-check-in-ci.md))。
  計測だけを行う `bin/budget-check --measure-to <結果のファイル> [予算の一覧のパス]` と、結果のファイルから書き込むだけの `bin/budget-check --report-from <結果のファイル> [--dry-run] [--fail-on-violation]` もある。
  計測のコマンドは、`GH_TOKEN`、`GITHUB_TOKEN`、`GH_ENTERPRISE_TOKEN`、`GITHUB_ENTERPRISE_TOKEN` を消した環境で動かす。
  CI では、計測と書き込みを別のジョブに分け、計測のジョブにトークンを渡さない。書き込みの `gh` は `label create`、`issue create`、`issue comment` だけで、`--attach` と `gh issue artifact` は使わない ([ADR 0132](adr/0132-budget-check-separate-measure-and-report.md)、[ADR 0135](adr/0135-budget-check-report-allows-label-create.md))。
- 形式検証の既定は Lean 4 とする。競合、ロックの取り合い、デッドロックなど、並行処理の操作順序を探索するときは、[tla-plus スキル](../agents/skills/tla-plus/SKILL.md) に従い、TLA+ でモデルを書いて TLC で検査する。
- Lean 4 の公理と定理の依存関係を調べる手順は `lean-dependencies` スキルに置く。結果は対象リポジトリの `docs/lean-dependencies.md` (範囲を絞ったときは `docs/lean-dependencies-<範囲>.md`) に書き、調べるたびに同じ文書を更新する。`docs/research/` に置く決まりの例外である。図は公理を上にした `flowchart TB` で描き、`sorry` に感染した定理に印を付ける ([ADR 0147](adr/0147-lean-dependencies-skill.md))。
  定理は、どこからも使われない結論の定理と、ほかの定理に使われる補題に分け、結論の定理と公理にだけ概要となぜ必要かを文章で書き、補題は命題と使われる先の表にする。モジュールの依存図を一枚置き、定理が 40 個を超えるモジュールの図は結論の定理だけを描く。lakefile の無いプロジェクトは `import` の順に `lean -o` でコンパイルする ([ADR 0148](adr/0148-lean-dependencies-at-scale.md))。
- `chat-log` で過去の会話から文脈を戻す手順は `context-restore` スキルに置く。
  セッションの始めと、過去の決定や経緯を聞かれたときと、前のセッションの続きを頼まれたときに使う ([ADR 0123](adr/0123-context-restore-skill.md))。
- 文書を変えたら、指示者に出す前に `close-reading` で精読する。標準は `tier2` とし、難易度が高いときは `tier1` に上げる ([ADR 0168](adr/0168-define-human-and-agent-tier-devices.md))。
  ADR、仕様書、README の節を足したり組み直したり、新しい文書を書いたりしたときは全文を、小さな変更は差分を読む (読む範囲は `close-reading` スキルに書く) ([ADR 0123](adr/0123-context-restore-skill.md))。
- Codex の全リポジトリ共通の指示は `codex/AGENTS.md`。`.claude/CLAUDE.md` と同じ内容で、Claude Code に特有のところ (出力の言語の主語、hook の設定の場所、`/goal`、「モデルの使い分け」のモデルと役割の名前) だけを
  Codex 向けに変え、`~/.codex/AGENTS.md` の Python の決まりを足した。2 つのファイルは手で合わせる ([ADR 0114](adr/0114-codex-agents-md.md))。
- Codex でも、PreToolUse の hook (`codex/hooks.json`) で `adr-guard codex-hook --allow-status` を動かし、`apply_patch` と `Bash` によるコミット済みの ADR の変更を止める。
  hook は、メンテナーが Codex の `/hooks` で信頼するまで動かない。`codex-hook` は adr-guard 0.11.0 から ([ADR 0115](adr/0115-codex-adr-guard-hook.md))。
- Codex の既定のモデルは `gpt-6-astra` (`~/.codex/config.toml`。dotfiles では管理しない)。サブエージェントの役割は `codex/agents/` に置き、Claude Code のエージェントに対応させる: `tier1` (`gpt-6-astra`、推論 `medium`、モデルの既定。[ADR 0126](adr/0126-audit-skill.md))・`tier2` (`gpt-6-sol`、推論 `medium`)・`tier3` (`gpt-6-luna`、推論 `medium`。[ADR 0168](adr/0168-define-human-and-agent-tier-devices.md))。
  使い分けは `codex/AGENTS.md` の「モデルの使い分け」に書く ([ADR 0117](adr/0117-codex-model-roles.md))。
- Gemini CLI の設定は `gemini/settings.json`、全リポジトリ共通の指示は `gemini/GEMINI.md`、サブエージェントは `gemini/agents/` に置く ([ADR 0150](adr/0150-gemini-cli-config.md))。既定のモデルは `gemini-2.5-pro`、サブエージェントは `tier1` (`gemini-2.5-pro`)・`tier2` (`gemini-2.5-flash`)・`tier3` (`gemini-2.5-flash-lite`) とし、共有スキルは `~/.agents/skills/` から読み込む。`BeforeTool` で `adr-guard claude-hook --allow-status`、`AfterTool` で `bin/prh-claude-hook` を動かす。
- Antigravity のフックは `antigravity/hooks.json`、サブエージェントは `antigravity/agents/` に置き、全リポジトリ共通の指示 (`gemini/GEMINI.md`) と共有スキル (`~/.agents/skills/`) を Gemini CLI と共用する ([ADR 0151](adr/0151-antigravity-config.md)、[ADR 0152](adr/0152-antigravity-model-tiers.md)、[ADR 0168](adr/0168-define-human-and-agent-tier-devices.md)、[ADR 0175](adr/0175-gemini-helium-for-tier2-and-tier3.md)、[ADR 0176](adr/0176-antigravity-tier1-to-carbon.md)、[ADR 0180](adr/0180-antigravity-tier2-to-neon.md))。モデルは、既定と `tier1` が `Gemini 4 Carbon` (`pro`)、`tier2` が `Gemini 4 Neon` (`flash`、既定 `effort`)、`tier3` が `Gemini Helium (Minimal)` (`flash`、`effort` を既定値にする原則の Gemini 向け例外は `tier3` のみ) に対応させ、サブエージェントのツールは `tier1` が `read_file`・`run_command`、`tier2` が `read_file`・`edit_file`・`write_file`・`run_command`、`tier3` が `run_command`・`read_file` とする。`PreToolUse` (`write_file`・`edit_file`) で `bin/adr-guard-antigravity-hook` が `toolCall` を `Edit`・`MultiEdit`・`Write` (`content` 付き) に変換して `adr-guard claude-hook --allow-status` へ渡し、`decision` JSON を返す。`PostToolUse` では `bin/prh-antigravity-hook` が `bin/prh-claude-hook` の指摘を `overwriteResult` で返す。
- Claude Code が Markdown のファイルを書くと (Write・Edit・MultiEdit)、hook `bin/prh-claude-hook` (`PostToolUse`) が、prh の辞書 `prh/prh.yml` で
  過剰な日本語訳 (「ウィンドウ」を `窓` と書くなど) を検査する。直す表記があれば、表記の一覧と辞書の場所を Claude に知らせる (書き込みは取り消さない)。
  コードブロックとインラインのコードは検査しない。辞書の規則は、実際に取り違えたものから足す。手で検査するときは
  `prh --rules ~/dotfiles/prh/prh.yml <ファイル>` ([ADR 0078](adr/0078-prh-dictionary-and-claude-hook.md))。
  Codex でも、`codex/hooks.json` の `PostToolUse` で同じ hook を動かす。Codex の `apply_patch` (`Bash` の中のパッチを含む) では、パッチの `Add File`・`Update File`・`Move to` の行のパスを、
  hook の入力の `cwd` からの相対か絶対として読み、そのうちの Markdown を検査する。
- ステータスラインには、モデル名・ディレクトリ名・費用を出す (jq を 1 回だけ起動する)。コンテキストの使用率は usage-hint が出すので出さない ([ADR 0057](adr/0057-remaining-improvements-2.md))。
- mod `usage-hint` (`.claude/mods/usage-hint/`) が、入力欄の下に `5h 23% · 7d 41% · Fable 12% · ctx 37%` の形で
  使用量を表示する ([ADR 0004](adr/0004-usage-hint-mod.md))。
  - 値が無い項目は `--`。75% を超えた項目は暗めの黄色 (`#b39020`)、90% を超えた項目は暗めの赤 (`#b5403a`) にし
    ([ADR 0005](adr/0005-usage-hint-warning-color.md), [0060](adr/0060-usage-hint-danger-color.md))、ラベルは太字にする ([ADR 0006](adr/0006-usage-hint-bold-labels.md))。
  - セッション開始直後は、前回保存したレートリミットの値と、ローカルで推定したコンテキストの使用率を出す ([ADR 0008](adr/0008-usage-hint-initial-values.md))。
  - セッションを開いたときと、その後 1 分ごとに、`$.session.usage()` から表示の値を更新する ([ADR 0063](adr/0063-usage-hint-periodic-refresh.md))。
    ウィンドウが空なら直前のウィンドウを残し、リセット時刻を過ぎたウィンドウは 0% にする。どの画面も表示していない (`$.session.surfaces()` が空の) 間は更新しない。
    セッションを閉じると止めるが、`/clear` の後は同じプロセスで会話が続くので止めない ([ADR 0065](adr/0065-usage-hint-keep-refresh-after-clear.md))。
    保存は API の応答と、使用量の API から Fable の値を取ったときに行う。
  - Fable の週の使用率は、API の応答には Fable にリクエストしたときしか入らないので、Claude Code の `/usage` と同じ使用量の API
    (`https://api.anthropic.com/api/oauth/usage`) から、セッションを開いたときと、その後 5 分ごと (表示中のセッションだけ) に取る。
    認証は `$.session.authorize()` の handle だけを使う。取れないときは直前の値を残す ([ADR 0074](adr/0074-usage-hint-fable-from-usage-api.md))。
  - 型検査は、mod のディレクトリで `tsc --noEmit -p .` を実行する。型定義 (`.claude-plugin/types/`) は
    Claude Code が mod を読み込んだときに生成する ([ADR 0061](adr/0061-usage-hint-type-check.md))。`tsc` は mise で入れた TypeScript 7
    (`npm:typescript`。[ADR 0062](adr/0062-typescript-7-via-mise.md))。
- mod `task-marks` (`.claude/mods/task-marks/`) が、デスクトップアプリで、タスクの一覧を横のペイン「タスク」に出す
  ([ADR 0091](adr/0091-task-marks-mod.md))。
  - TaskCreate・TaskUpdate・TaskList・TodoWrite の呼び出しの結果から、mod が一覧を組み立てる。標準のタスクリストは変えられないので、そのまま残る。
  - 完了は `[完了] 件名` を緑の太字で、作業中は `[作業中] 件名`、未着手は `[未着手] 件名` を dim で出す。
    入りきらないときは古い完了の項目から省き、省いた数を出す。
  - ペインは、セッションで最初のタスクが作られたときに開く。`/task-marks` でも開ける。CLI だけのセッションでは開かず、描かない。
- `bin/orch` は、Claude から `codex exec` / `claude -p` へ作業を委譲する道具。モデルは別名で指定する
  (`opus`、`sonnet`、`haiku`、`fable`、`sol`。既定値は環境変数 `ORCH_MODEL_<別名>` で上書きできる。[ADR 0024](adr/0024-orch-models-and-headless-install.md))。
  `spawn`、`wait`、`collect`、`cleanup --role` は、role の名前が空か、ASCII の英数字、`_`、`-` 以外の文字を含むとき、何にも触れずに終了コード 1 で終わる。`--role` の後に値が無いときも 1 で終わる ([ADR 0131](adr/0131-orch-validate-role.md))。

## その他のコマンド (`bin/`)

| コマンド                                        | 内容                                                                                                                                                                                                                                      |
| ----------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `rtouch <パス>`                                 | 親ディレクトリを作ってからファイルを作る                                                                                                                                                                                                  |
| `docker-sh <イメージ> …`、`figrm <サービス> …`  | `docker run --rm -it`、`docker compose run --rm` の短縮                                                                                                                                                                                   |
| `short-pwd`                                     | カレントディレクトリを短縮して表示する                                                                                                                                                                                                    |
| `cargo-clone-target`                            | linked worktree の `target` が無いとき、親 checkout の `target` を `.cargo-lock` や登録済み worktree を除いて APFS クローンする ([ADR 0153](adr/0153-cargo-target-clone-and-profile.md)) |

## 自作のツール (mise で入れる)

別のリポジトリで管理している自作のツールを、mise で入れる ([ADR 0031](adr/0031-command-finder-key-and-rust-tools-via-mise.md))。仕様はそれぞれのリポジトリを参照。

| コマンド | 内容 | 入れ方 |
|---|---|---|
| `send-to-kindle` | ファイルを Kindle のメールアドレスへ送る (https://github.com/tett23/send-to-kindle) | GitHub のリリースのバイナリ |
| `shorten-path` | パスを短縮して表示する。`bin/short-pwd` が使う (https://github.com/tett23/shorten-path) | GitHub のリリースのバイナリ |
| `peg-hs` | Haskell の PEG パーサーの生成器。nvim で LSP サーバー (`peg-hs lsp`) を使う (https://github.com/tett23/peg-hs。[ADR 0099](adr/0099-nvim-peg-hs-lsp.md)) | GitHub のリリースのバイナリ (pre-release も含める) |

## CI

GitHub Actions (`.github/workflows/ci.yml`) で次を確かめる。

- シェルスクリプトの shellcheck
- zsh のテスト (`zsh/tests/*.test.zsh` をすべて。[ADR 0046](adr/0046-fix-audit-non-breaking.md))
- コミット済みの ADR・記録が変更されていないこと、文書の ADR の参照にリンクがあること、各 ADR にステータスの行がちょうど 1 つあること、
  ADR の番号が重複していないこと (`check-numbers`)、ステータスの状態の遷移が許されたものであること
  (adr-guard 0.13.1 の action。ステータスの行とリンクだけの変更は許可する。[ADR 0032](adr/0032-adr-guard.md), [0066](adr/0066-adr-guard-0-8-in-ci.md), [0121](adr/0121-adr-guard-0-13-in-ci.md))
- nix-darwin の設定の評価 (`nix eval`。Nix は `DeterminateSystems/determinate-nix-action@v3` で入れる。[ADR 0046](adr/0046-fix-audit-non-breaking.md))

同じブランチ・PR の古い実行は取り消し、各ジョブには時間の上限を付けている ([ADR 0046](adr/0046-fix-audit-non-breaking.md))。自前のパッケージのビルドと、
usage-hint と task-marks の mod のテストは CI では行わない (メンテナーの判断。[ADR 0046](adr/0046-fix-audit-non-breaking.md))。

workflow の `uses:` はタグのまま書き、`.github/workflows/actions.lock` (`gh actions-lock` が作る lockfile) に各参照のコミットを記録する。
別の workflow (`.github/workflows/verify-lockfile.yml`) が、`gh actions-lock --verify` で lockfile が workflow と合うかを確かめる。
gh の拡張 `github/gh-actions-lock` の版は、`gh extension install --pin` で固定する。
action の版を上げるとき (タグが動いたとき、新しいメジャー版にするとき) は、`gh actions-lock --relock` か、`uses:` を直した後の `gh actions-lock` で lockfile を更新し、その差分をコミットする。Dependabot は入れない ([ADR 0141](adr/0141-ci-actions-lockfile-and-installer-hash.md))。

## ADR の運用

- 実装の前に ADR を書く。ファイル名は `docs/adr/0001-feature-details.md` のように 4 桁の連番を付ける。
- コミットした ADR はステータスの行を除いて変更しない。仕様を変えるときは新しい ADR を作る。
- 監査や計測の記録 (`docs/audits/`、`docs/benchmarks/`) も、コミットした後は変更しない ([ADR 0066](adr/0066-adr-guard-0-8-in-ci.md))。dotfiles の監査の記録は、単数形の `docs/audit/` から `docs/audits/` に移した ([ADR 0129](adr/0129-standard-docs-layout.md))。
- この規則は adr-guard (https://github.com/tett23/adr-guard) で、git の pre-commit hook (`.githooks/pre-commit`)・
  Claude Code の hook (`.claude/settings.json`。全リポジトリで有効)・CI の `adr` ジョブの 3 か所で強制する ([ADR 0032](adr/0032-adr-guard.md))。
  - adr-guard が変更を許すのは、ステータスの行 (`Status:` で始まる行。各 ADR にちょうど 1 つ。`--allow-status`) と、
    ADR の参照のリンクだけの変更 (`--allow-links`)。記録にはどちらも効かない。
    pre-commit hook は `adr-guard pre-commit --allow-status --allow-links`、Claude Code の hook は `adr-guard claude-hook --allow-status` で検査する ([ADR 0064](adr/0064-adr-guard-allow-options.md))。
  - 文書 (`.md`) の中の ADR の参照 (`ADR 0001` の形) には、ADR のファイルへのリンクが要る。pre-commit hook がリンクの無い参照を拒否する。`adr-guard links --fix` で直せる ([ADR 0064](adr/0064-adr-guard-allow-options.md))。
  - 意図して ADR や記録を書き換えるときは、その書き換えだけの 1 つのコミットにし、pre-commit hook は環境変数 `ADR_GUARD_ALLOW=<理由>`、
    CI はコミットのメッセージのトレーラー `ADR-Guard-Allow: <理由>` で許可する ([ADR 0066](adr/0066-adr-guard-0-8-in-ci.md))。
  - ステータスの行は `Status: <トークン>` の形で書く。トークンは `proposed`、`accepted`、`accepted-pending`、`superseded-pending`、`rejected`、`discarded`、`deprecated`、
    または `superseded [<変更の JSON 配列>]` である。変更の要素は `{"part":<部分の名前か null>,"by":[<リポジトリのルートからのパス>]}` である ([ADR 0121](adr/0121-adr-guard-0-13-in-ci.md))。
  - 新しい ADR は `Status: proposed` でコミットし、採択は後のコミットでステータスを `accepted` か `accepted-pending` に変えて記録する。
    pre-commit hook と CI は状態の遷移を検査し、追加の時点で `accepted` の ADR を拒否する。遷移の検査は `--allow-status`、`ADR_GUARD_ALLOW`、トレーラーでは免除されない ([ADR 0121](adr/0121-adr-guard-0-13-in-ci.md))。
  - 決定を変えたときは、元の ADR のステータスを `superseded [...]` にする。`adr-guard trace` で修正の連なりをたどれる ([ADR 0121](adr/0121-adr-guard-0-13-in-ci.md))。
  - ADR の番号を重複させない。CI が `adr-guard check-numbers` で検査する ([ADR 0121](adr/0121-adr-guard-0-13-in-ci.md))。
  - `ADR 0001` の直前の語が `/` や `-` を含むと、その語はディレクトリやモジュールの修飾子として読まれ、リンクのテキストに含める。
    ほかのリポジトリの ADR は、リンクのテキストごと外部リンクにして書く ([ADR 0121](adr/0121-adr-guard-0-13-in-ci.md))。
  - [ADR 0001](adr/0001-curl-sh-install.md)〜[0025](adr/0025-send-to-kindle-single-file.md) のステータスの行は、もとは `- Status:` で書いていたが、
    adr-guard 0.8.0 が認める `Status:` に書き換えた ([ADR 0066](adr/0066-adr-guard-0-8-in-ci.md))。
    その後、すべての ADR のステータスの行を、adr-guard 0.13.1 の移行スクリプトで新形式に移した ([ADR 0121](adr/0121-adr-guard-0-13-in-ci.md))。
  - `core.hooksPath` は clone ごとの設定で、`install.sh` が設定する。

### 破棄・却下した ADR

- [ADR 0040](adr/0040-trailing-blank-line.md) (却下): nvim で保存するときにファイルの末尾に空行を 1 行残す。整形ツール (prettier・gofmt・rubocop など) が
  末尾の空行を消すため、ほかのリポジトリの CI の検査 (`prettier --check` など) に引っかかり、保存のたびに undo の履歴も
  増えるため、採らなかった。nvim は既定 (`fixendofline`) どおり、最後の行の後に改行を 1 つ付けて保存する。
- [ADR 0077](adr/0077-mygo-cli.md) (破棄): MyGo の CLI (`mygo`) を mise の npm バックエンドで入れる。依存の一覧で管理するほど使わず、
  0.x で破壊的な変更に追従し続けるのも負担で、いずれ使わなくなる見込みのため、取りやめた。使うときは、README のとおりプロジェクトごとに
  `bunx mygo-cli` や `go tool mygo` で呼ぶ。
- [ADR 0094](adr/0094-nvim-golem-lsp-without-semantic-tokens.md) (破棄): nvim で Golem の LSP の semantic tokens を止め、`.gm` で日本語を打つと
  1 文字に平均 791.6ms かかる遅さを直す。採択の前に `~/.local/bin/golem` が新しくなり、同じ測り方で平均 2.1ms になって遅さが再現しなくなったため、取りやめた。
  Golem は今も semantic tokens を知らせながら要求を処理できず、変更のたびにエラー (`window/showMessage`) を送るが、これは Golem の側で直す。
