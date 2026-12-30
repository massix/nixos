{
  config,
  inputs,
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

    theme = {
      mode = mkOption {
        type = types.enum [
          "follow"
          "dark"
          "light"
        ];
        default = "follow";
        description = ''
          Which theme Zed uses.  `follow` switches between the dark and the
          light theme with the system appearance (Zed's `system` mode); `dark`
          and `light` always use that one, whatever the system does.
        '';
      };

      dark = mkOption {
        type = types.str;
        default = "One Dark";
        description = ''
          Name of the theme used in dark mode.  It has to be built into Zed or
          installed by an extension, which this module does not do.
        '';
      };

      light = mkOption {
        type = types.str;
        default = "One Light";
        description = ''
          Name of the theme used in light mode.  It has to be built into Zed or
          installed by an extension, which this module does not do.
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

    kubernetes = {
      directories = mkOption {
        type = types.listOf types.str;
        default = [
          "k8s"
          "kubernetes"
          "manifests"
          "clusters"
          "flux"
          "kustomize"
          "base"
          "overlays"
        ];
        description = ''
          Directory names (matched at any depth) whose YAML files get the
          Kubernetes schema from yaml-language-server.  Together with the
          temporary files of `sofka` (`sofka-edit-*/resource.yaml`) this is the
          only place the schema is attached: there is no catch-all `*.yaml`,
          because yaml-language-server cannot tell a manifest from any other
          YAML file by its content.
        '';
      };

      version = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "1.31.0";
        description = ''
          Kubernetes version (`x.y.z`) of the schema used for built-in types
          (`yaml.kubernetesVersion`).  Null keeps the default of the installed
          yaml-language-server.
        '';
      };
    };

    crdSnippets = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = ''
          Install YAML snippets which insert the
          `# yaml-language-server: $schema=<url>` modeline of a CRD from the
          Datree CRDs-catalog, one per catalog entry (about 3900).

          Usage: on an empty line of a YAML file type the prefix, e.g.
          `crd`, then part of the kind and of the API group, in this order
          (`crdhelmrelease` or `crd_helmrelease_helm`), and pick the entry
          with the version you want.  The snippet is the whole comment line,
          so use it on an empty line: inside an existing `# ` comment it would
          produce `# # yaml-language-server: ...`.  Zed does not restrict
          snippets to code, they are offered inside comments too.

          Only CRDs of the catalog are covered, the same ones
          yaml-language-server uses for `kubernetesCRDStore`; CRDs which exist
          only in a cluster have no entry.

          The catalog is the `crds-catalog-index` flake input, a single file
          pinned to a CRDs-catalog commit (in the URL in `flake.nix`, and by
          hash in `flake.lock`).  Update it to the latest upstream commit
          with `just update-crds-catalog`; `just update` does not move it.
          The snippets file is generated at build time (no
          import-from-derivation).
        '';
      };

      catalog = mkOption {
        type = types.path;
        default = inputs.crds-catalog-index;
        defaultText = lib.literalExpression "inputs.crds-catalog-index";
        description = ''
          `index.yaml` of a CRDs-catalog: a map from API group to a list of
          `{ apiVersion, filename, kind, name }`.
        '';
      };

      prefix = mkOption {
        type = types.strMatching "[a-z0-9_]+";
        default = "crd";
        description = ''
          Prefix of every snippet, followed by `_<kind>_<group>_<version>`
          (lowercase, anything which is not a letter or digit becomes `_`).
          Letters, digits and underscores only: Zed only matches a snippet
          prefix made of a single word.
        '';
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

    defaultEditor = mkEnableOption ''
      set zed as default editor (`EDITOR`, `KUBE_EDITOR`).  Zed is invoked as
      `zed --new --wait`: every file opens in a separate window, never in the
      active project, and the calling tool waits until it is closed
    '';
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
        # The Just extension would download its own just-lsp otherwise.
        just-lsp = server (getExe' pkgs.just-lsp "just-lsp") [ ];
      };

      # File globs for yaml-language-server's `yaml.schemas`.  It prefixes every
      # glob with `**/` and matches it against the whole path (picomatch), and
      # a `!` glob excludes.
      kubernetesGlobs =
        # `sofka` edits resources in `$TMPDIR/sofka-edit-*/resource.yaml`.
        [ "sofka-edit-*/resource.yaml" ]
        ++ lib.concatMap (dir: [
          "${dir}/**/*.yaml"
          "${dir}/**/*.yml"
        ]) cfg.kubernetes.directories
        # Not manifests, even when they live in the directories above:
        # kustomize's own file, and Helm charts and values (Zed opens those as
        # Helm anyway, this keeps the server from ever mixing them up).
        ++ [
          "!kustomization.yaml"
          "!kustomization.yml"
          "!Chart.yaml"
          "!values*.yaml"
          "!templates/**"
          "!charts/**"
        ];

      # The CRD catalog yaml-language-server fetches schemas from (its own
      # default, spelled out because the modeline snippets must point at the
      # very same one).
      crdCatalogUrl = "https://raw.githubusercontent.com/datreeio/CRDs-catalog/main";

      # One snippet per catalog entry, in Zed's snippet format, built with jq
      # in a derivation: the catalog is YAML, which Nix cannot read, and the
      # output is only built when the configuration is, never evaluated.
      #
      # - The key is the catalog `filename`, unique by construction.
      # - The prefix is one word (see `crdSnippets.prefix`): kind, group and
      #   version, the latter taken from the entry `name` (`helmrelease_v2`).
      # - `\\$` is Zed's escape for a literal `$`, which would otherwise start
      #   a snippet variable.
      # - The schema URL is `<catalog>/<filename>`, exactly where the server
      #   looks up a custom resource.
      crdSnippetsFile =
        pkgs.runCommand "zed-yaml-crd-snippets.json"
          {
            nativeBuildInputs = [
              pkgs.yq-go
              pkgs.jq
            ];
          }
          ''
            yq -p yaml -o json '.' ${cfg.crdSnippets.catalog} > catalog.json
            jq \
              --arg prefix ${lib.escapeShellArg cfg.crdSnippets.prefix} \
              --arg url ${lib.escapeShellArg crdCatalogUrl} '
                [ .[][] ]
                | map({
                    key: .filename,
                    value: {
                      prefix: ($prefix + "_" + .kind + "_" + (.filename | split("/")[0]) + "_" + (.name | split("_") | last)
                               | ascii_downcase | gsub("[^a-z0-9_]"; "_")),
                      body: "# yaml-language-server: \\$schema=\($url)/\(.filename)",
                      description: "\(.kind) \(.apiVersion), Datree CRDs-catalog"
                    }
                  })
                | from_entries
              ' catalog.json > $out

            # Guard against collapsed entries: one snippet per catalog CRD.
            expected=$(jq '[ .[][] ] | length' catalog.json)
            actual=$(jq 'length' $out)
            if [ "$expected" != "$actual" ] || [ "$actual" -eq 0 ]; then
              echo "expected $expected snippets, got $actual" >&2
              exit 1
            fi
          '';

      fluxSchema = "https://raw.githubusercontent.com/fluxcd-community/flux2-schemas/refs/heads/main/all.json";
      fluxGlobs = [
        "helmrelease*.yaml"
        "helmrepository*.yaml"
        "gitrepository*.yaml"
        "ocirepository*.yaml"
        "ks.yaml"
        "*.flux.yaml"
      ];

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
        #
        # Schemas, compared with Neovim (schemastore.nvim + yaml-companion):
        # - SchemaStore: yaml-language-server's own catalogue, enabled here
        #   (Neovim disables it in favour of schemastore.nvim).
        # - Kubernetes: the `kubernetes` keyword is bound to manifest
        #   locations (`massix.zed-editor.kubernetes.directories`) and to the
        #   temporary files of `sofka`.  With `kubernetesCRDStore` the server
        #   picks the schema of a custom resource from the Datree CRD catalogue
        #   by `apiVersion`/`kind` (this is what yaml-companion's Datree
        #   selection does by hand), Flux kinds included.
        # - Flux: the fluxcd-community schema, as in Neovim, bound only to
        #   Flux-specific file names, because it is a `oneOf` of Flux kinds and
        #   flags every other document.
        #
        # What Neovim has and Zed cannot: yaml-companion detects Kubernetes
        # files by their `apiVersion`/`kind` anywhere on disk, whereas
        # yaml-language-server only follows globs; and nothing here reads CRDs
        # from a live cluster, so CRDs outside the Datree catalogue are not
        # validated.  Workaround for both, per file, is a modeline:
        #   # yaml-language-server: $schema=<url-or-path>
        yaml-language-server.settings.yaml = {
          validate = true;
          hover = true;
          # Formatting is done by yamlfmt, as in Neovim and Helix.
          format.enable = false;
          schemaStore.enable = true;
          kubernetesCRDStore = {
            enable = true;
            url = crdCatalogUrl;
          };
          schemas = {
            kubernetes = kubernetesGlobs;
            ${fluxSchema} = fluxGlobs;
          };
        }
        // optionalAttrs (cfg.kubernetes.version != null) {
          kubernetesVersion = cfg.kubernetes.version;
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
      # Prettier keeps short objects and arrays on one line.  Biome can expand
      # every one of them (`jq` style) and, unlike `jq`, accepts comments and
      # trailing commas, so JSONC files keep their comments.  The same
      # arguments are used by Helix and Neovim: keep them in sync.
      biomeJson = formatter (getExe' pkgs.biome "biome") [
        "format"
        "--stdin-file-path"
        "{buffer_path}"
        "--json-formatter-expand=always"
        "--json-formatter-indent-style=space"
        "--json-formatter-indent-width=2"
        "--json-parse-allow-comments=true"
        "--json-parse-allow-trailing-commas=true"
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
          formatter = biomeJson;
        };
        # Zed's own name for JSON with comments (tsconfig.json, settings.json,
        # ...); it would otherwise keep the default formatter.
        JSONC.formatter = biomeJson;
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
        # Task runners: `make` and `taskfile` only highlight (and run tasks),
        # just-lsp is the server of `just`.
        "just"
        "make"
        "taskfile"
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
        theme = {
          # Zed calls following the system appearance `system`.
          mode = if cfg.theme.mode == "follow" then "system" else cfg.theme.mode;
          inherit (cfg.theme) dark light;
        };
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
      # `--new` opens the file in its own window instead of the active project
      # (a temporary `sofka`/`kubectl edit` file does not belong to it; the
      # flag also wins over an already open project containing the file).
      # `--wait` keeps the calling tool blocked until that file is closed.
      home.sessionVariables = mkIf cfg.defaultEditor {
        EDITOR = "zed --new --wait";
        KUBE_EDITOR = "zed --new --wait";
      };
      # Zed reads `snippets/<language>.json`, the language being `yaml` here;
      # Helm and Ansible are languages of their own and get none.
      xdg.configFile."zed/snippets/yaml.json" = mkIf cfg.crdSnippets.enable {
        source = crdSnippetsFile;
      };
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
