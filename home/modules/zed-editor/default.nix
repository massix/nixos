{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.massix.zed-editor;
  inherit (lib)
    getExe
    getExe'
    mkEnableOption
    mkIf
    mkOption
    optionalAttrs
    recursiveUpdate
    types
    ;
  jsonFormat = pkgs.formats.json { };
in
{
  options.massix.zed-editor = {
    enable = mkEnableOption "Zed editor, as a third editor next to Neovim and Helix";

    package = mkOption {
      type = types.nullOr types.package;
      default = pkgs.zed-editor;
      description = ''
        Zed package to install.  Set to null when the application is managed
        outside of Nix (Homebrew on macOS).
      '';
    };

    extra-packages = mkOption {
      type = types.listOf types.package;
      default = [ ];
      description = ''
        List of extra packages to install together with Zed.
      '';
    };

    settings = mkOption {
      inherit (jsonFormat) type;
      default = { };
      description = ''
        Configuration written to Zed's {file}`settings.json`, merged on top of
        the generated settings.
        See <https://zed.dev/docs/configuring-zed>.
      '';
    };

    helixMode = mkEnableOption ''
      Helix-style modal keybindings (Zed's `helix_mode`, which also enables
      Vim keybindings).  Sets `vim.use_system_clipboard` to "never" so yank,
      delete and paste use internal registers like Helix.  Zed's Helix mode is
      still a work in progress; see <https://zed.dev/docs/helix>.
    '';

    font = {
      family = mkOption {
        type = types.nullOr types.str;
        default = config.massix.ghostty.extraSettings."font-family" or null;
        defaultText = lib.literalMD ''
          the `massix.ghostty.extraSettings."font-family"` value, when set
        '';
        description = ''
          Font family for Zed's editor buffer and integrated terminal.  Null
          keeps Zed's default (`.ZedMono`, which aliases to Lilex).
        '';
      };

      size = mkOption {
        type = types.nullOr types.ints.positive;
        default =
          let
            size = config.massix.ghostty.extraSettings."font-size" or null;
          in
          if size != null && builtins.match "[0-9]+" size != null then lib.strings.toInt size else null;
        defaultText = lib.literalMD ''
          the `massix.ghostty.extraSettings."font-size"` value, parsed as a number
        '';
        description = ''
          Font size in pixels for Zed's editor buffer and integrated terminal.
          Null keeps Zed's default.  Ghostty stores its font size as a string,
          so it is converted to a number here.
        '';
      };
    };

    terminal.shell = mkOption {
      type = types.nullOr types.str;
      default = if config.programs.fish.enable then getExe config.programs.fish.package else null;
      defaultText = lib.literalMD "the fish executable when `programs.fish` is enabled, else Zed's default";
      description = ''
        Program run by Zed's integrated terminal.  Null keeps the system
        default shell.  Absolute, because Zed is a GUI app launched from the
        Dock.
      '';
    };

    opencode = {
      enable = mkOption {
        type = types.bool;
        default = config.massix.opencode.enable;
        defaultText = lib.literalExpression "config.massix.opencode.enable";
        description = ''
          Declare OpenCode (`opencode acp`) as an external agent for the Agent
          Panel.  Done here rather than installed from Zed's ACP registry,
          because `settings.json` is a read-only store symlink.
        '';
      };

      command = mkOption {
        type = types.str;
        default =
          let
            inherit (pkgs.stdenv.hostPlatform) isDarwin isAarch64;
            inherit (config.massix.opencode) package;
          in
          if package != null then
            getExe' package "opencode"
          else if isDarwin then
            # No Nix package: opencode comes from Homebrew, whose prefix
            # depends on the architecture.
            "${if isAarch64 then "/opt/homebrew" else "/usr/local"}/bin/opencode"
          else
            "opencode";
        defaultText = lib.literalMD ''
          the `massix.opencode.package` binary, else the Homebrew one on macOS
        '';
        description = ''
          Absolute path of the opencode executable.  Zed is a GUI app launched
          from the Dock, so PATH is not relied upon.
        '';
      };
    };

    claude = {
      enable = mkOption {
        type = types.bool;
        default = config.massix.claude-code.enable;
        defaultText = lib.literalExpression "config.massix.claude-code.enable";
        description = ''
          Declare Claude Code as an external ACP agent for the Agent Panel, via
          `claude-agent-acp`.  Called with the unwrapped `claude` executable from
          `massix.claude-code.package`, because the adapter delivers settings via
          `--initialize-fields=settings`, which Claude Code rejects when
          `claudeWrapped`'s `--settings` flag is also present.
        '';
      };

      command = mkOption {
        type = types.str;
        default = getExe' pkgs.claude-agent-acp "claude-agent-acp";
        defaultText = lib.literalMD "the `claude-agent-acp` executable";
        description = ''
          Absolute path of the ACP adapter executable.  Zed is a GUI app
          launched from the Dock, so PATH is not relied upon.
        '';
      };
    };

    nixd = {
      nixos = mkOption {
        type = types.str;
        default = "elendil";
        description = "Name of the `nixosConfigurations` entry nixd completes NixOS options from.";
      };
      home-manager = mkOption {
        type = types.str;
        default = "massi@mithrandir";
        description = "Name of the `homeConfigurations` entry nixd completes Home Manager options from.";
      };
      nix-darwin = mkOption {
        type = types.str;
        default = "mithrandir";
        description = "Name of the `darwinConfigurations` entry nixd completes nix-darwin options from.";
      };
    };

    languages = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Render language-server / formatter settings (and install the Zed
        extensions they need) for the languages covered by the Neovim and
        Helix catalogues.  Linters which are not language servers are not
        part of it.
      '';
    };
  };

  config = mkIf cfg.enable (
    let
      # The Zed settings below only point at binaries.  Zed is a GUI app
      # launched from the Dock on macOS, so every server and formatter is
      # addressed by its absolute nix-store path instead of relying on PATH.
      # Server and language names are the ones Zed (or the extension providing
      # them) registers, not the names of the binaries: they are case sensitive.

      # `lsp.<server>.binary`.  Zed does not add any argument to a binary taken
      # from the settings, so the ones the server needs have to be spelled out.
      server = path: arguments: {
        binary = {
          inherit path;
        }
        // optionalAttrs (arguments != [ ]) { inherit arguments; };
      };

      lspBinaries = {
        # Built into Zed.
        typescript-language-server =
          server (getExe' pkgs.typescript-language-server "typescript-language-server")
            [
              "--stdio"
            ];
        json-language-server =
          server (getExe' pkgs.vscode-langservers-extracted "vscode-json-language-server")
            [
              "--stdio"
            ];
        yaml-language-server = server (getExe' pkgs.yaml-language-server "yaml-language-server") [
          "--stdio"
        ];
        bash-language-server = server (getExe' pkgs.bash-language-server "bash-language-server") [
          "start"
        ];
        gopls = server (getExe' pkgs.gopls "gopls") [ ];
        pyright = server (getExe' pkgs.pyright "pyright-langserver") [ "--stdio" ];
        ruff = server (getExe' pkgs.ruff "ruff") [ "server" ];

        # Provided by extensions (see `extensions` below).
        nixd = server (getExe' pkgs.nixd "nixd") [ ];
        lua-language-server = server (getExe' pkgs.lua-language-server "lua-language-server") [ ];
        terraform-ls = server (getExe' pkgs.terraform-ls "terraform-ls") [ "serve" ];
        dockerfile-language-server = server (getExe' pkgs.dockerfile-language-server "docker-langserver") [
          "--stdio"
        ];
        # The Nginx, Helm and Ansible extensions name their server after the
        # extension, not after the binary.
        nginx = server (getExe' pkgs.nginx-language-server "nginx-language-server") [ ];
        helm = server (getExe' pkgs.helm-ls "helm_ls") [ "serve" ];
        ansible = server (getExe' pkgs.ansible-language-server "ansible-language-server") [ "--stdio" ];
        tinymist = server (getExe' pkgs.tinymist "tinymist") [ ];
      };

      # Server settings, ported from `home/modules/helix/languages.nix`.
      #
      # How Zed hands them over differs per server:
      # - `settings` answer the server's `workspace/configuration` requests.
      #   Zed looks the requested section up by its exact name in the object
      #   the adapter returns: built-in adapters return `settings` as is (so
      #   its keys are the sections: `yaml`), while the Nix and Ansible
      #   extensions wrap it under a key named after the server themselves
      #   (so `settings` is the content of the `nixd` / `ansible` section).
      # - `initialization_options` are merged over what the adapter sends in
      #   `initialize`, for every server.
      lspSettings = {
        # nixd requests the `nixd` section, which the Nix extension fills with
        # `settings`, hence no `nixd` key here.
        nixd.settings =
          let
            flake = ''builtins.getFlake "${config.xdg.configHome}/nixos"'';
          in
          {
            # `<nixpkgs>` is not set in a flake-only setup, use the input.
            nixpkgs.expr = "(${flake}).inputs.nixpkgs.legacyPackages.\${builtins.currentSystem}";
            options = {
              nixos.expr = ''(${flake}).nixosConfigurations."${cfg.nixd.nixos}".options'';
              home-manager.expr = ''(${flake}).homeConfigurations."${cfg.nixd.home-manager}".options'';
              nix-darwin.expr = ''(${flake}).darwinConfigurations."${cfg.nixd.nix-darwin}".options'';
            };
          };

        # No gopls settings: Zed already sends the same inlay hints as Helix
        # (assignVariableTypes, compositeLiteral*, constantValues,
        # functionTypeParameters, parameterNames, rangeVariableTypes) as its
        # default `initialization_options`.

        # yaml-language-server requests the `yaml` and `[yaml]` sections,
        # which the built-in adapter takes from `settings` (the Helix
        # `redhat.telemetry` key is never requested, so it is dropped).
        yaml-language-server.settings.yaml = {
          validate = true;
          hover = true;
          # Formatting is done by yamlfmt, as in Neovim and Helix.
          format.enable = false;
        };

        # The Terraform extension sends no options of its own: the server
        # gets these as `initializationOptions`, as in Zed's Terraform docs.
        terraform-ls.initialization_options = {
          terraform.timeout = "30s";
          validation.enableEnhancedValidation = true;
          experimentalFeatures.prefillRequiredFields = true;
        };

        # The extension nests these under an `ansible` key on its own.
        ansible.settings = {
          ansible.path = getExe' pkgs.ansible "ansible";
          executionEnvironment.enabled = false;
          validation = {
            enabled = true;
            lint = {
              enabled = true;
              path = getExe' pkgs.ansible-lint "ansible-lint";
            };
          };
        };
      };

      # External formatters.  They read the buffer from stdin and write the
      # result to stdout.
      formatter = command: arguments: {
        external = { inherit command arguments; };
      };
      prettier = formatter (getExe' pkgs.prettier "prettier") [
        "--stdin-filepath"
        "{buffer_path}"
      ];
      stylua = formatter (getExe' pkgs.stylua "stylua") [
        "--stdin-filepath"
        "{buffer_path}"
        "-"
      ];
      nixfmt = formatter (getExe' pkgs.nixfmt "nixfmt") [ "-" ];
      # gofumpt reads stdin when it has no argument ("-" is taken as a file).
      gofumpt = formatter (getExe' pkgs.gofumpt "gofumpt") [ ];
      yamlfmt = formatter (getExe' pkgs.yamlfmt "yamlfmt") [ "-" ];
      fish_indent = formatter (getExe' pkgs.fish "fish_indent") [ ];
      typstyle = formatter (getExe' pkgs.typstyle "typstyle") [ ];

      # Keys of `languages` are Zed language names.  Servers listed without
      # "..." replace the ones Zed would start by default.
      jsLanguage = {
        language_servers = [ "typescript-language-server" ];
        formatter = prettier;
      };

      languageSettings = {
        TypeScript = jsLanguage;
        TSX = jsLanguage;
        JavaScript = jsLanguage;
        JSON = {
          language_servers = [ "json-language-server" ];
          formatter = prettier;
        };
        Markdown.formatter = prettier;
        YAML = {
          language_servers = [ "yaml-language-server" ];
          formatter = yamlfmt;
        };
        Ansible.formatter = yamlfmt;
        Lua = {
          language_servers = [ "lua-language-server" ];
          formatter = stylua;
        };
        Python = {
          language_servers = [
            "pyright"
            "ruff"
          ];
          formatter.language_server.name = "ruff";
        };
        Nix = {
          language_servers = [ "nixd" ];
          formatter = nixfmt;
        };
        Go = {
          language_servers = [ "gopls" ];
          formatter = gofumpt;
          inlay_hints.enabled = true;
        };
        "Shell Script" = {
          language_servers = [ "bash-language-server" ];
          # Neither Neovim nor Helix format shell scripts.
          format_on_save = "off";
        };
        Fish.formatter = fish_indent;
        Terraform = {
          language_servers = [ "terraform-ls" ];
          formatter = "language_server";
        };
        "Terraform Vars" = {
          language_servers = [ "terraform-ls" ];
          formatter = "language_server";
        };
        Dockerfile = {
          language_servers = [ "dockerfile-language-server" ];
          formatter = "language_server";
        };
        Nginx = {
          language_servers = [ "nginx" ];
          formatter = "language_server";
        };
        Helm = {
          language_servers = [ "helm" ];
          # Neither Neovim nor Helix format Helm templates.
          format_on_save = "off";
        };
        Typst = {
          language_servers = [ "tinymist" ];
          formatter = typstyle;
        };
      };

      # Zed has no yaml flavours: Helm and Ansible are languages of their own,
      # and only attached to the files listed here.
      fileTypes = {
        Helm = [
          "**/templates/**/*.tpl"
          "**/templates/**/*.yaml"
          "**/templates/**/*.yml"
          "**/helmfile.d/**/*.yaml"
          "**/helmfile.d/**/*.yml"
          "**/values*.yaml"
        ];
        Ansible = [
          "**playbook*.yml"
          "**playbook*.yaml"
          "**/roles/*/defaults/*.yml"
          "**/roles/*/defaults/*.yaml"
          "**/roles/*/handlers/*.yml"
          "**/roles/*/handlers/*.yaml"
        ];
      };

      # Languages and servers which are not built into Zed.  Installed by Zed
      # on its first start (`auto_install_extensions`), so this needs network.
      extensions = [
        "nix"
        "lua"
        "fish"
        "terraform"
        "dockerfile"
        "nginx"
        "helm"
        "ansible"
        "typst"
        "clojure"
      ];

      defaultSettings = {
        format_on_save = "on";
        languages = languageSettings;
        lsp = recursiveUpdate lspBinaries lspSettings;
        file_types = fileTypes;
      };

      # https://zed.dev/docs/ai/external-agents#custom-agents
      agentSettings = {
        agent_servers =
          optionalAttrs cfg.opencode.enable {
            OpenCode = {
              type = "custom";
              inherit (cfg.opencode) command;
              args = [ "acp" ];
            };
          }
          // optionalAttrs cfg.claude.enable {
            Claude = {
              type = "custom";
              inherit (cfg.claude) command;
              args = [ ];
              env = {
                DISABLE_AUTOUPDATER = "1";
              }
              // optionalAttrs (config.massix.claude-code.package != null) {
                CLAUDE_CODE_EXECUTABLE = getExe' config.massix.claude-code.package "claude";
              };
            };
          };
      };

      # https://zed.dev/docs/reference/all-settings
      generalSettings = {
        # The app is updated by Homebrew (or Nix), never by itself.
        auto_update = false;
        # Run `direnv export json`: the shell hook never fires, since the
        # direnv hook lives in fish while Zed captures the environment with zsh.
        load_direnv = "direct";
        telemetry = {
          diagnostics = false;
          metrics = false;
        };
        session.trust_all_worktrees = true;
      }
      // optionalAttrs cfg.helixMode {
        helix_mode = true;
        vim.use_system_clipboard = "never";
      }
      // optionalAttrs (cfg.font.family != null) {
        buffer_font_family = cfg.font.family;
      }
      // optionalAttrs (cfg.font.size != null) {
        buffer_font_size = cfg.font.size;
      }
      // {
        terminal =
          optionalAttrs (cfg.terminal.shell != null) {
            shell.program = cfg.terminal.shell;
          }
          // optionalAttrs (cfg.font.family != null) {
            font_family = cfg.font.family;
          }
          // optionalAttrs (cfg.font.size != null) {
            font_size = cfg.font.size;
          };
      };

      generatedSettings =
        generalSettings
        // optionalAttrs cfg.languages defaultSettings
        // optionalAttrs (cfg.opencode.enable || cfg.claude.enable) agentSettings;
    in
    {
      home.packages = lib.optionals (cfg.extra-packages != [ ]) cfg.extra-packages;
      programs.zed-editor = {
        enable = true;
        inherit (cfg) package;
        extensions = lib.optionals cfg.languages extensions;
        userSettings = recursiveUpdate generatedSettings cfg.settings;

        # Zed rewrites these files from its own settings UI, so keep them as
        # read-only store symlinks, like every other tool in this repo.
        mutableUserSettings = false;
        mutableUserKeymaps = false;
        mutableUserTasks = false;
        mutableUserDebug = false;
      };
    }
  );
}
