#!/bin/sh
#
# install.sh - curl | sh 用のエントリポイント (冪等)
#
# 使い方:
#   curl -fsSL https://raw.githubusercontent.com/tett23/dotfiles/HEAD/install.sh | sh
#
# やること (docs/adr/0001-curl-sh-install.md):
#   1. Xcode Command Line Tools の確認 / インストール
#   2. リポジトリを $DOTFILES に HTTPS で clone (既にあれば pull)
#   3. origin を SSH の URL に切り替える (docs/adr/0016)
#   4. bootstrap.sh (Nix → nix-darwin / home-manager / GUI アプリ / dotfiles のリンク)
#   5. mise install (言語 / ツール)
#   6. ghcup で Haskell の ghc・cabal (docs/adr/0050。DOTFILES_SKIP_HASKELL=1 で省ける)
#   7. worktree-cleaner (docs/adr/0154。既にあればスキップ)
#   8. git の hook (.githooks) を有効にする (docs/adr/0032)
#
# 環境変数で上書き可能: DOTFILES, DOTFILES_REPO, DOTFILES_BRANCH, DOTFILES_REMOTE, WORKTREE_CLEANER_REPO
#
# NOTE: `| sh` で実行されるため POSIX sh で書くこと。
#       ダウンロードが途中で切れても部分実行されないよう、全体を main で包んでいる。
set -eu

DOTFILES="${DOTFILES:-$HOME/dotfiles}"
DOTFILES_REPO="${DOTFILES_REPO:-https://github.com/tett23/dotfiles.git}"
DOTFILES_BRANCH="${DOTFILES_BRANCH:-master}"

# GitHub の HTTPS の URL を SSH の URL に変換する。それ以外はそのまま返す
ssh_url_of() {
  case "$1" in
  https://github.com/*)
    repo=${1#https://github.com/}
    printf 'git@github.com:%s.git\n' "${repo%.git}"
    ;;
  *) printf '%s\n' "$1" ;;
  esac
}

# clone 後の origin (docs/adr/0016)
DOTFILES_REMOTE="${DOTFILES_REMOTE:-$(ssh_url_of "$DOTFILES_REPO")}"
WORKTREE_CLEANER_REPO="${WORKTREE_CLEANER_REPO:-https://github.com/tett23/worktree-cleaner.git}"

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m==> WARN:\033[0m %s\n' "$*" >&2; }
die() {
  printf '\033[1;31m==> ERROR:\033[0m %s\n' "$*" >&2
  exit 1
}

# .gitmodules 等の SSH URL を、SSH 鍵の無い新規マシンでも取得できるよう HTTPS に読み替える
git_https() {
  git -c url.https://github.com/.insteadOf=git@github.com: "$@"
}

# 1. Xcode Command Line Tools (git に必要)
ensure_xcode_clt() {
  [ "$(uname -s)" = "Darwin" ] || return 0
  if xcode-select -p >/dev/null 2>&1; then
    log "Xcode Command Line Tools はインストール済み"
    return 0
  fi

  log "Xcode Command Line Tools をインストールします (GUI のダイアログに従ってください)"
  xcode-select --install >/dev/null 2>&1 || true

  # curl | sh では stdin がスクリプト本体なので read では待てない。ポーリングする
  until xcode-select -p >/dev/null 2>&1; do
    sleep 5
  done
  log "Xcode Command Line Tools をインストールしました"
}

# 2. リポジトリの取得
fetch_repo() {
  if [ -d "$DOTFILES/.git" ]; then
    log "リポジトリは取得済み: $DOTFILES (pull --ff-only を試みます)"
    git_https -C "$DOTFILES" pull --ff-only ||
      warn "pull できませんでした。現在の内容のまま続行します"
    return 0
  fi

  if [ -e "$DOTFILES" ]; then
    die "$DOTFILES が既に存在しますが git リポジトリではありません"
  fi

  log "clone します: $DOTFILES_REPO → $DOTFILES"
  git clone --branch "$DOTFILES_BRANCH" "$DOTFILES_REPO" "$DOTFILES"
}

# 3. origin を SSH の URL に切り替える (push できるようにする。docs/adr/0016)
# このスクリプトの中の pull は git_https で HTTPS に読み替えるので、
# SSH 鍵がまだ無くても再実行できる
set_origin() {
  current=$(git -C "$DOTFILES" remote get-url origin)
  if [ "$current" = "$DOTFILES_REMOTE" ]; then
    return 0
  fi
  log "origin を切り替えます: $current → $DOTFILES_REMOTE"
  git -C "$DOTFILES" remote set-url origin "$DOTFILES_REMOTE"
}

# 画面にログインしているか (GUI セッションの launchd ドメインがあるか)。
# ログインしていないと home-manager が LaunchAgent (colima) を登録できず、bootstrap.sh が失敗する (docs/adr/0024)
has_gui_session() {
  [ "$(uname -s)" = "Darwin" ] || return 0
  launchctl print "gui/$(id -u)" >/dev/null 2>&1
}

# 4. Nix / nix-darwin。対話入力 (sudo 等) のため、可能なら端末を stdin に渡す
run_bootstrap() {
  log "bootstrap.sh を実行します"
  if (: </dev/tty) 2>/dev/null; then
    "$DOTFILES/bootstrap.sh" </dev/tty
  else
    "$DOTFILES/bootstrap.sh"
  fi
}

# 画面にログインしていない状態での失敗は、LaunchAgent の登録以外は済んでいるので、警告して続ける。
# ログインしている状態での失敗は別の原因なので止める (docs/adr/0024)
BOOTSTRAP_INCOMPLETE=0
run_bootstrap_allowing_headless() {
  if run_bootstrap; then
    return 0
  fi
  has_gui_session && die "bootstrap.sh が失敗しました"
  warn "画面にログインしていないため、LaunchAgent (colima) を登録できませんでした。続けます"
  BOOTSTRAP_INCOMPLETE=1
}

# nix-darwin / home-manager 適用直後は PATH に入っていないため明示的に追加する
ensure_nix_in_path() {
  PATH="/etc/profiles/per-user/$(id -un)/bin:/run/current-system/sw/bin:$HOME/.nix-profile/bin:$PATH"
  export PATH
}

# 5. mise 管理の言語 / ツール
# (dotfiles のリンクは bootstrap.sh の darwin-rebuild switch で home-manager が張る。docs/adr/0015)
install_mise_tools() {
  ensure_nix_in_path

  if ! command -v mise >/dev/null 2>&1; then
    warn "mise が見つかりません。新しいシェルで 'mise install' を実行してください"
    return 0
  fi

  log "mise install を実行します (初回は時間がかかります)"
  mise install --yes ||
    warn "mise install が失敗しました。新しいシェルで 'mise install' を再実行してください"
}

# 6. Haskell の ghc・cabal (mise で入れた ghcup で、latest を入れて既定にする。docs/adr/0050)。
# ghc は大きいので、DOTFILES_SKIP_HASKELL=1 で省ける
install_haskell() {
  if [ "${DOTFILES_SKIP_HASKELL:-0}" = 1 ]; then
    log "DOTFILES_SKIP_HASKELL=1 のため、ghc・cabal は入れません"
    return 0
  fi
  if ! command -v mise >/dev/null 2>&1; then
    warn "mise が見つからないため、ghc・cabal は入れません"
    return 0
  fi
  log "ghcup で ghc・cabal を入れます (初回は時間がかかります)"
  { mise exec -- ghcup install ghc latest --set && mise exec -- ghcup install cabal latest --set; } ||
    warn "ghc・cabal を入れられませんでした。新しいシェルで 'ghcup install ghc latest --set' などを再実行してください"
}

# 7. worktree-cleaner (workspace-cleanup が使う。既にあれば再導入せず冪等に保つ。docs/adr/0154)
install_worktree_cleaner() {
  ensure_nix_in_path
  if [ -x "$HOME/.local/bin/worktree-cleaner" ]; then
    log "worktree-cleaner はインストール済み"
    return 0
  fi
  if ! command -v mise >/dev/null 2>&1; then
    warn "mise が見つからないため、worktree-cleaner は入れません"
    return 0
  fi
  log "worktree-cleaner を入れます"
  mkdir -p "$HOME/.local/bin"
  mise exec -- cargo install --git "$WORKTREE_CLEANER_REPO" --locked --root "$HOME/.local" ||
    warn "worktree-cleaner を入れられませんでした。新しいシェルで再実行してください"
}

# 8. git の hook (コミット済みの ADR の変更を adr-guard で拒否する。docs/adr/0032)。
# core.hooksPath は clone ごとの設定なので、ここで有効にする。adr-guard は mise install で入る
enable_git_hooks() {
  log "git の hook (.githooks) を有効にします"
  git -C "$DOTFILES" config core.hooksPath .githooks
}

main() {
  log "dotfiles のインストールを開始します (dest: $DOTFILES)"
  ensure_xcode_clt
  fetch_repo
  set_origin
  run_bootstrap_allowing_headless
  install_mise_tools
  install_haskell
  install_worktree_cleaner
  enable_git_hooks
  if [ "$BOOTSTRAP_INCOMPLETE" -eq 1 ]; then
    warn "画面にログインしてから、次を実行して LaunchAgent を登録してください:"
    warn "  sudo darwin-rebuild switch --flake $DOTFILES#dione"
    return 0
  fi
  log "すべて完了しました。新しいシェルを開いてください。"
}

if [ "${DOTFILES_INSTALL_TEST:-0}" != 1 ]; then
  main "$@"
fi
