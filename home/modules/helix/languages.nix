{
  lib,
  flakePath,
  linting,
  efmConfig,
}:
let
  # Language servers are referenced by their command name: the binaries are
  # installed by `home/modules/neovim/languages`, so there is a single list of
  # packages and nothing here breaks where a package is unavailable.
  withLint = servers: servers ++ lib.optional linting "efm";

  # Formatters have to read stdin and write stdout.  Where Helix has no
  # formatter configured, it falls back to the language server.
  formatters = {
    yamlfmt = {
      command = "yamlfmt";
      args = [ "-" ];
    };
    nixfmt = {
      command = "nixfmt";
      args = [ "-" ];
    };
    stylua = {
      command = "stylua";
      args = [
        "--stdin-filepath"
        "%{buffer_name}"
        "-"
      ];
    };
    gofumpt.command = "gofumpt";
    prettier = {
      command = "prettier";
      args = [
        "--stdin-filepath"
        "%{buffer_name}"
      ];
    };
    ruff = {
      command = "ruff";
      args = [
        "format"
        "--stdin-filename"
        "%{buffer_name}"
        "-"
      ];
    };
    typstyle.command = "typstyle";
  };

  # Neovim treats these as yaml flavours (`yaml.gitlab`, `yaml.ghaction`,
  # `yaml.ansible`).  Helix languages are the equivalent: they reuse the yaml
  # grammar (and, through `queryAliases`, its queries) but get their own
  # language servers and linters.
  yamlFlavours = {
    gitlab-ci = {
      globs = [
        ".gitlab-ci.yml"
        ".gitlab-ci.yaml"
      ];
      servers = [ "gitlab-ci-ls" ];
    };
    github-actions = {
      globs = [
        ".github/workflows/*.yml"
        ".github/workflows/*.yaml"
      ];
      servers = [ ];
    };
    ansible = {
      globs = [
        "*playbook*.yml"
        "*playbook*.yaml"
        "roles/*/defaults/*.yml"
        "roles/*/defaults/*.yaml"
        "roles/*/handlers/*.yml"
        "roles/*/handlers/*.yaml"
      ];
      servers = [ "ansible-language-server" ];
    };
  };

  yamlLanguages = lib.mapAttrsToList (name: flavour: {
    inherit name;
    scope = "source.yaml.${name}";
    grammar = "yaml";
    file-types = map (glob: { inherit glob; }) flavour.globs;
    comment-token = "#";
    indent = {
      tab-width = 2;
      unit = "  ";
    };
    language-servers = withLint (flavour.servers ++ [ "yaml-language-server" ]);
    formatter = formatters.yamlfmt;
  }) yamlFlavours;
in
{
  # Languages which need the queries of another one (see default.nix).
  queryAliases = lib.attrNames yamlFlavours;

  languages = {
    language-server = {
      nixd.config.nixd = {
        nixpkgs.expr = "import <nixpkgs> {}";
        options = {
          nixos.expr = ''(builtins.getFlake "${flakePath}").nixosConfigurations.elendil.options'';
          home-manager.expr = ''(builtins.getFlake "${flakePath}").homeConfigurations."massi@elendil".options'';
          nix-darwin.expr = ''(builtins.getFlake "${flakePath}").darwinConfigurations.mithrandir.options'';
        };
      };

      # Helix replaces (does not merge) the `config` table of built-in servers.
      gopls.config.hints = {
        assignVariableTypes = true;
        compositeLiteralFields = true;
        compositeLiteralTypes = true;
        constantValues = true;
        functionTypeParameters = true;
        parameterNames = true;
        rangeVariableTypes = true;
      };

      yaml-language-server.config = {
        redhat.telemetry.enabled = false;
        yaml = {
          validate = true;
          hover = true;
          # Formatting is done by yamlfmt, as in Neovim.
          format.enable = false;
        };
      };

      terraform-ls.config = {
        terraform.timeout = "30s";
        validation.enableEnhancedValidation = true;
        experimentalFeatures.prefillRequiredFields = true;
      };

      # ansible-lint is enabled here, since Helix cannot run nvim-lint's
      # equivalent (Neovim turns it off for the same reason).
      ansible-language-server.config.ansible = {
        ansible.useFullyQualifiedCollectionNames = true;
        ansibleLint.enabled = true;
        executionEnvironment.enabled = false;
      };

      nginx-language-server.command = "nginx-language-server";
      gitlab-ci-ls.command = "gitlab-ci-ls";
    }
    // lib.optionalAttrs linting {
      efm = {
        command = "efm-langserver";
        args = [
          "-c"
          "${efmConfig}"
        ];
      };
    };

    language = [
      # Helix attaches ansible-language-server to every yaml file by default.
      {
        name = "yaml";
        language-servers = withLint [ "yaml-language-server" ];
        formatter = formatters.yamlfmt;
      }
      {
        name = "docker-compose";
        language-servers = withLint [ "yaml-language-server" ];
        formatter = formatters.yamlfmt;
      }
      {
        name = "nix";
        language-servers = withLint [ "nixd" ];
        formatter = formatters.nixfmt;
      }
      {
        name = "lua";
        language-servers = withLint [ "lua-language-server" ];
        formatter = formatters.stylua;
      }
      {
        name = "python";
        language-servers = withLint [
          "pyright"
          "ruff"
        ];
        formatter = formatters.ruff;
      }
      {
        name = "dockerfile";
        language-servers = withLint [ "docker-langserver" ];
      }
      {
        name = "nginx";
        language-servers = [ "nginx-language-server" ];
      }
      {
        name = "go";
        formatter = formatters.gofumpt;
      }
      {
        name = "javascript";
        formatter = formatters.prettier;
      }
      {
        name = "typescript";
        formatter = formatters.prettier;
      }
      {
        name = "typst";
        formatter = formatters.typstyle;
      }
    ]
    ++ lib.optional linting {
      name = "env";
      language-servers = [ "efm" ];
    }
    ++ yamlLanguages;
  };
}
