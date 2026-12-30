{
  description = "tett23 dotfiles: nix-darwin + home-manager (aarch64-darwin)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";  # LnL7/nix-darwin から移転 (docs/adr/0014)
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    claude-code = {
      url = "github:sadjow/claude-code-nix";
      # nixpkgs を二重に持たないよう自分の nixpkgs にそろえる (docs/adr/0014)
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, nix-darwin, home-manager, claude-code }:
    let
      system = "aarch64-darwin";
      username = "tett23";
      homeDirectory = "/Users/tett23";
      hostname = "dione";

      pkgs = import nixpkgs {
        inherit system;
        overlays = [ claude-code.overlays.default ];
        config.allowUnfree = true;
      };

      # nixpkgs に無いため自前で作るパッケージ (docs/adr/0012)
      claude-desktop = pkgs.callPackage ./nix/pkgs/claude-desktop.nix { };
      aquaskk = pkgs.callPackage ./nix/pkgs/aquaskk.nix { };

      # dotfiles の置き場所。リンクはここの実体を直接指す (docs/adr/0015)
      dotfilesDirectory = "${homeDirectory}/dotfiles";

      # CLI 群 (dependencies.md) と dotfiles のリンク。nix-darwin の home-manager で使う
      homeModule = { pkgs, config, lib, ... }:
        let
          # dotfiles の実体へのリンク。リポジトリの編集がすぐ反映される (docs/adr/0015)
          link = path: config.lib.file.mkOutOfStoreSymlink "${dotfilesDirectory}/${path}";
        in
        {
        # home.username・home.homeDirectory は、home-manager の nix-darwin モジュールが users.users から設定する (docs/adr/0046)
        home.stateVersion = "24.05";

        # dotfiles のリンク (旧 setup/install.sh。docs/adr/0015)
        home.file = {
          # Cargo の dev プロファイル設定。依存クレートのデバッグ情報を省き target を抑える (docs/adr/0153)
          ".cargo/config.toml".source = link "cargo/config.toml";
          # zsh は ~/.zshenv で ZDOTDIR (~/.config/zsh) を決めるので、これだけはホーム直下に置く (docs/adr/0042)
          ".zshenv".source = link "zsh/zshenv";
          ".claude/settings.json".source = link ".claude/settings.json";
          ".claude/CLAUDE.md".source = link ".claude/CLAUDE.md";
          # モデルを固定したサブエージェントの定義 (docs/adr/0111)
          ".claude/agents".source = link ".claude/agents";
          # Codex の全体の指示。.claude/CLAUDE.md から Codex 向けに作り、手で合わせる (docs/adr/0114)
          ".codex/AGENTS.md".source = link "codex/AGENTS.md";
          # Codex の hook。adr-guard でコミット済みの ADR の変更を止める (docs/adr/0115)
          ".codex/hooks.json".source = link "codex/hooks.json";
          # Codex のサブエージェントの役割。モデルを固定する (docs/adr/0117)
          ".codex/agents".source = link "codex/agents";
          # Gemini CLI の設定・全体の指示・サブエージェント (docs/adr/0150)
          ".gemini/settings.json".source = link "gemini/settings.json";
          ".gemini/GEMINI.md".source = link "gemini/GEMINI.md";
          ".gemini/agents".source = link "gemini/agents";
          # Antigravity のフック・サブエージェント (docs/adr/0151)
          ".gemini/config/hooks.json".source = link "antigravity/hooks.json";
          ".gemini/config/agents".source = link "antigravity/agents";
          # Claude Code と Codex で共有するスキル。管理していないスキルがあるので、スキルごとにリンクする (docs/adr/0118)
          ".claude/skills/doc-writing".source = link "agents/skills/doc-writing";
          ".claude/skills/docs-ci".source = link "agents/skills/docs-ci";
          ".claude/skills/research".source = link "agents/skills/research";
          ".claude/skills/release".source = link "agents/skills/release";
          ".claude/skills/close-reading".source = link "agents/skills/close-reading";
          ".claude/skills/adr".source = link "agents/skills/adr";
          ".claude/skills/context-restore".source = link "agents/skills/context-restore";
          ".claude/skills/roadmap".source = link "agents/skills/roadmap";
          ".claude/skills/security-audit".source = link "agents/skills/security-audit";
          ".claude/skills/conformance-audit".source = link "agents/skills/conformance-audit";
          ".claude/skills/lean-dependencies".source = link "agents/skills/lean-dependencies";
          ".claude/skills/tla-plus".source = link "agents/skills/tla-plus";
          ".claude/skills/workspace-cleanup".source = link "agents/skills/workspace-cleanup";
          ".claude/skills/human-device".source = link "agents/skills/human-device";
          ".claude/skills/coding".source = link "agents/skills/coding";
          ".claude/skills/wcag-2-2-aa".source = link "agents/skills/wcag-2-2-aa";
          ".agents/skills/doc-writing".source = link "agents/skills/doc-writing";
          ".agents/skills/docs-ci".source = link "agents/skills/docs-ci";
          ".agents/skills/research".source = link "agents/skills/research";
          ".agents/skills/release".source = link "agents/skills/release";
          ".agents/skills/close-reading".source = link "agents/skills/close-reading";
          ".agents/skills/adr".source = link "agents/skills/adr";
          ".agents/skills/context-restore".source = link "agents/skills/context-restore";
          ".agents/skills/roadmap".source = link "agents/skills/roadmap";
          ".agents/skills/security-audit".source = link "agents/skills/security-audit";
          ".agents/skills/conformance-audit".source = link "agents/skills/conformance-audit";
          ".agents/skills/lean-dependencies".source = link "agents/skills/lean-dependencies";
          ".agents/skills/tla-plus".source = link "agents/skills/tla-plus";
          ".agents/skills/workspace-cleanup".source = link "agents/skills/workspace-cleanup";
          ".agents/skills/human-device".source = link "agents/skills/human-device";
          ".agents/skills/coding".source = link "agents/skills/coding";
          ".agents/skills/wcag-2-2-aa".source = link "agents/skills/wcag-2-2-aa";
          "Library/Application Support/Code/User/settings.json".source = link "vscode/settings.json";
          "Library/Application Support/Code/User/keybindings.json".source = link "vscode/keybindings.json";
          "Library/Application Support/Code/User/snippets".source = link "vscode/snippets";
          "Library/Application Support/AquaSKK/keymap.conf".source = link "skk/keymap.conf";
          # NablaSKK の設定。設定アプリで保存すると、dotfiles のファイルが書き換わる (docs/adr/0081, 0086)
          "Library/Application Support/NablaSKK/keymap.conf".source = link "nablaskk/keymap.conf";
          "Library/Application Support/NablaSKK/kana-rule.conf".source = link "nablaskk/kana-rule.conf";
          "Library/Application Support/NablaSKK/settings.conf".source = link "nablaskk/settings.conf";
          "Library/Application Support/NablaSKK/dictionaries.conf".source = link "nablaskk/dictionaries.conf";
        };
        xdg.configFile = {
          # git・tmux・zsh・rubocop は XDG の場所の設定を読む (docs/adr/0042)
          "git/config".source = link "git/config";
          "git/ignore".source = link "git/ignore";
          "tmux/tmux.conf".source = link "tmux/tmux.conf";
          "zsh/.zshrc".source = link "zsh/zshrc";
          "zsh/.zshrc.mine".source = link "zsh/zshrc.mine"; # zshrc と分けておきたい設定 (docs/adr/0043)
          "rubocop/config.yml".source = link "rubocop/config.yml";
          "nvim".source = link "nvim";
          "karabiner".source = link "karabiner";
          "bat/config".source = link "bat/config";
          "ghostty/config".source = link "ghostty/config";
          # gh の設定。hosts.yml は認証情報を持つので管理しない (docs/adr/0112)
          "gh/config.yml".source = link "gh/config.yml";
          "mise/config.toml".source = link "mise/config.toml";
          # mise は、入れたツールのハッシュをこのロックファイルで確かめ、書き換える (docs/adr/0134)
          "mise/mise.lock".source = link "mise/mise.lock";
          # tmux-nova は Nix で入れる (docs/adr/0029)。nova.tmux は自分の置き場所から scripts/ を読むため、
          # ファイル単体ではなくディレクトリをリンクする
          "tmux/plugins/tmux-nova".source = "${pkgs.tmuxPlugins.tmux-nova}/share/tmux-plugins/tmux-nova";
        };
        home.packages = [
          pkgs.claude-code
          pkgs.codex   # codex-cli
          pkgs.gemini-cli
          pkgs.git
          pkgs.curl
          pkgs.fzf
          pkgs.ghq
          pkgs.tmux
          pkgs.neovim
          pkgs.direnv
          pkgs.jq
          pkgs.eza
          pkgs.bat
          # bat-extras のうち、ripgrep・git の差分を bat で出すものだけ (docs/adr/0057)
          pkgs.bat-extras.batgrep
          pkgs.bat-extras.batdiff
          pkgs.fd
          pkgs.ripgrep  # rg
          pkgs.mise
          pkgs.awscli2  # awscli
          pkgs.gnused   # GNU sed
          pkgs.gawk     # GNU awk
          pkgs.gnumake  # GNU make
          pkgs.sqlite
          pkgs.gh
          pkgs.textlint
          pkgs.delta   # git pager (gitconfig で使用)
          pkgs.wget
          pkgs.tree-sitter  # nvim-treesitter (main) のパーサービルドに必要
          pkgs.docker          # docker CLI (エンジンは colima)
          pkgs.docker-compose  # docker compose
          pkgs.smartmontools # ストレージの SMART の情報を読む smartctl (docs/adr/0075)
          pkgs.alloy6 # Alloy 6 (コマンドは alloy6)。nixpkgs の alloy は 5 系 (docs/adr/0103)
          pkgs.z3 # SMT ソルバー (docs/adr/0105)
          pkgs.elan
          pkgs.tlaplus # TLA+ のモデル検査器 TLC (コマンドは tlc) (docs/adr/0179)
        ];

        # Docker のエンジンは colima を常駐させて使う (Docker Desktop から移行。docs/adr/0012)
        services.colima = {
          enable = true;
          # profiles を書くと既定の値が置き換わるので、isActive と isService も書く (docs/adr/0113)
          profiles.default = {
            isActive = true;
            isService = true;
            settings = {
              cpu = 2;
              memory = 2;
              disk = 100;
              runtime = "docker";
              vmType = "vz";
              mountType = "virtiofs";
            };
          };
        };

        # 使い終わった worktree と Rust の target を毎日 4 時 30 分に片付ける (docs/adr/0149, 0154)
        launchd.agents.workspace-cleanup = {
          enable = true;
          config = {
            Label = "com.tett23.workspace-cleanup";
            ProgramArguments = [
              "${dotfilesDirectory}/bin/workspace-cleanup"
              "--apply"
              "--worktree-root"
              "${homeDirectory}/.codex/worktrees"
              "${homeDirectory}/repositories/src/github.com/tett23"
            ];
            EnvironmentVariables = {
              PATH = "${homeDirectory}/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin";
            };
            StartCalendarInterval = {
              Hour = 4;
              Minute = 30;
            };
            StandardOutPath = "${homeDirectory}/Library/Logs/workspace-cleanup.log";
            StandardErrorPath = "${homeDirectory}/Library/Logs/workspace-cleanup.log";
          };
        };

        # /private/tmp の古い一時ファイルを毎日 4 時 45 分に片付ける (docs/adr/0155)
        launchd.agents.tmp-cleanup = {
          enable = true;
          config = {
            Label = "com.tett23.tmp-cleanup";
            ProgramArguments = [
              "${dotfilesDirectory}/bin/tmp-cleanup"
              "--apply"
              "/private/tmp"
            ];
            EnvironmentVariables = {
              PATH = "/usr/bin:/bin:/usr/sbin:/sbin";
            };
            StartCalendarInterval = {
              Hour = 4;
              Minute = 45;
            };
            StandardOutPath = "${homeDirectory}/Library/Logs/tmp-cleanup.log";
            StandardErrorPath = "${homeDirectory}/Library/Logs/tmp-cleanup.log";
          };
        };

        programs.home-manager.enable = true;
      };
    in {
      darwinConfigurations.${hostname} = nix-darwin.lib.darwinSystem {
        # system は nixpkgs.pkgs (aarch64-darwin で作った pkgs) から決まるので渡さない (docs/adr/0046)
        modules = [
          ({ lib, ... }: {
            nixpkgs.pkgs = pkgs;

            system.stateVersion = 5;
            # 適用したコミット (darwin-version で見られる。未コミットの変更があれば dirty の印が付く。docs/adr/0046)
            system.configurationRevision = self.rev or self.dirtyRev or null;
            system.primaryUser = username;
            # Determinate Nix が Nix 本体を管理するため nix-darwin 側の管理は無効化
            # (flakes/experimental-features は Determinate 側で有効化済み)
            nix.enable = false;
            programs.zsh = {
              enable = true;
              # 以下は自分の .zshrc が同等の処理をするので、/etc/zshrc では行わない (docs/adr/0011)。
              # 補完ファイルの配置 (enableCompletion) は残す
              enableGlobalCompInit = false;
              enableBashCompletion = false;
              promptInit = "";
            };

            # システムユーザー定義 (home-manager が home ディレクトリを参照する)
            users.users.${username} = {
              home = homeDirectory;
            };

            # GUI アプリ (dependencies.md)。/Applications/Nix Apps に置かれる (docs/adr/0012)
            environment.systemPackages = [
              pkgs.ghostty-bin
              pkgs.vscode
              claude-desktop
              pkgs.inkscape # nixpkgs にビルド済みの Inkscape.app がある (docs/adr/0072)
            ];

            # 入力メソッドは実体のファイルとして /Library/Input Methods に置く必要がある (docs/adr/0012)。
            # 初めて入れたときはログアウトが必要
            # ほかのモジュール (home-manager の適用など) の postActivation と並べて連結する。
            # 従来どおり先に実行するよう mkBefore にする (docs/adr/0046)
            system.activationScripts.postActivation.text = lib.mkBefore ''
              echo "installing AquaSKK to /Library/Input Methods..." >&2
              ${pkgs.rsync}/bin/rsync -a --delete --chmod=u+w \
                "${aquaskk}/Library/Input Methods/AquaSKK.app/" "/Library/Input Methods/AquaSKK.app/"
            '';
          })

          home-manager.darwinModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            # 既存のファイルやリンクと衝突したら、上書きせず .hm-backup を付けて退避する (docs/adr/0015)
            home-manager.backupFileExtension = "hm-backup";
            home-manager.users.${username} = homeModule;
          }
        ];
      };
    };
}
