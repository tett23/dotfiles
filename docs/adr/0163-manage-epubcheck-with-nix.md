# ADR 0163: EPUBCheck を Nix で管理する

Status: accepted-pending

## 文脈

EPUB の適合性を確認するため、dotfiles の依存として `epubcheck` を導入する。
ほかの CLI と同じ設定から、マシンのセットアップ時に利用できるようにする。

## 調査した事項

依存の一次ソースは `dependencies.md` であり、Nix 管理の CLI は `flake.nix` の `home.packages` に登録する。[ADR 0013](0013-generate-config-from-dependencies-with-claude.md)

現在の `flake.lock` で評価した `darwinConfigurations.dione.pkgs.epubcheck.version` は `5.3.0` である。

## 実装すること

`dependencies.md` の Nix 管理の CLI に `epubcheck` を追加し、`flake.nix` の `home.packages` に `pkgs.epubcheck` を登録する。バージョンは既存の nixpkgs 入力に従う。

## 不変条件

なし。既存パッケージの導入設定を追加する。

## 受けいれ条件

- A1: `dependencies.md` と `dione` の Home Manager の CLI 一覧に EPUBCheck がある。
- A2: `aarch64-darwin` のパッケージをビルドし、その `epubcheck --version` が成功する。

## テスト設計

- A1: Nix の設定を評価し、`home.packages` にパッケージが含まれることを確かめる。
- A2: `pkgs.epubcheck` を `nix build --no-link` でビルドし、生成したパスから `epubcheck --version` を実行する。

## トレードオフ

EPUBCheck の版は nixpkgs の更新と連動する。

## 参考文献

- [EPUBCheck 公式サイト](https://www.w3.org/publishing/epubcheck/)
