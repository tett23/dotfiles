# dotfiles のロードマップ

この文書は、このリポジトリにまだ無いものを書く。
今の振る舞いは[仕様書](specifications.md)に書き、ここには書かない。
「扱う事項」の節に載る項目は、どれもまだ無い。
そのほかに、実装と自動のテストは終わったが、ADR の受けいれ条件が求める手作業 (確かめと、GitHub の設定などの操作) が残っている項目を「手で確かめる項目」にまとめる。
これらの ADR は `accepted` にしてあり、残りの手作業はこの節だけで追う。
「扱う事項」の項目は、着手するときに ADR を作る。
実装を終えたら項目を消し、振る舞いを仕様書に書く。

## 扱う事項

- **lua-lsp を有効にし直す**：Claude Code のプラグイン `lua-lsp` は、メモリをリークするので無効にしている ([ADR 0137](adr/0137-disable-lua-lsp-plugin-for-now.md))。新しい nvim がリリースされてリークが直ったら、[ADR 0137](adr/0137-disable-lua-lsp-plugin-for-now.md) を `superseded` にする新しい ADR を書き、`.claude/settings.json` の値を `true` に戻し、仕様書を直し、この項目を消す。

## 手で確かめる項目

- **Codex で prh の指摘がモデルに届くか ([ADR 0130](adr/0130-codex-prh-hook.md) の A3)**（2026-11-20 9:40 より後に確かめる）：Codex に辞書の表記 (`窓` など) を含む Markdown を書かせ、hook の出力がモデルに渡ることをメンテナーが確かめる。Codex の利用の上限が戻るのを待つためである。確かめた結果をコミットのメッセージに書き、この項目を消す。
- **監査の記録に、tier1 が何も変えなかったかの一行が入るか ([ADR 0143](adr/0143-auditor-read-only-checks.md) の A2)**（次の監査で確かめる）：次に `tier1` に監査を任せたときに、記録に、前後で作業ツリーが変わったかの一行があることを確かめる。確かめた結果をコミットのメッセージに書き、この項目を消す。
- **サブエージェントの報告に、前置きと締めの文が無いか ([ADR 0145](adr/0145-terse-subagent-reports.md) の A3)**（次にサブエージェントに作業を任せたときに確かめる）：`tier3` か `tier2` に作業を一つ任せ、報告の最初と最後の文が答えか根拠であることを確かめる。確かめた結果をコミットのメッセージに書き、この項目を消す。
- **lean-dependencies スキルで文書ができ、二度目に更新されるか ([ADR 0147](adr/0147-lean-dependencies-skill.md) の A4)**（golem の下書きの扱いを決めた後に確かめる）：golem でスキルを動かし、`docs/lean-dependencies.md` ができること、もう一度動かしたときに同じ文書が更新されることを確かめる。golem の下書きの `docs/lean-dependencies.md` は同じパスなので、先に消すか移す。確かめた結果をコミットのメッセージに書き、この項目を消す。
- **適用した `tlc` で TLC の検査が動くか ([ADR 0179](adr/0179-tlc-via-nix.md) の A2 と A3)**（メンテナーが `sudo darwin-rebuild switch` で適用した後に確かめる）：`command -v tlc` が、Nix で入れた `tlc` のパス (`/etc/profiles/per-user/` か `/nix/store/` の下) を返すことを確かめる。続けて、ADR の「テスト設計」の二つのロックのモデルを、サンドボックスの外で検査する。取得順が同じ `same.cfg` では、終了コード 0 で 5 distinct states の探索を完了すること、逆の `reversed.cfg` では、終了コード 11 で「Deadlock reached」と 3 状態の反例を示すことを確かめる。確かめた結果をコミットのメッセージに書き、この項目を消す。
