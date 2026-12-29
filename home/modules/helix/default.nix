{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.massix.helix;
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    mkPackageOption
    types
    ;

  efm = import ./efm.nix { inherit pkgs; };
  inherit
    (import ./languages.nix {
      inherit lib;
      flakePath = "${config.xdg.configHome}/nixos";
      linting = cfg.linting.enable;
      efmConfig = efm.configFile;
    })
    languages
    queryAliases
    ;

  # Helix looks queries up by language name, not by grammar name.  Languages
  # that reuse the yaml grammar need their own (empty) queries inheriting from
  # it, like the built-in `docker-compose` does.
  queryFiles = [
    "highlights"
    "indents"
    "injections"
    "textobjects"
  ];
  queries = lib.listToAttrs (
    lib.concatMap (
      language:
      map (file: {
        name = "helix/runtime/queries/${language}/${file}.scm";
        value.text = "; inherits: yaml\n";
      }) queryFiles
    ) queryAliases
  );
in
{
  options.massix.helix = {
    enable = mkEnableOption "Helix editor, configured to match the Neovim setup";
    package = mkPackageOption pkgs "helix" { };
    theme = mkOption {
      type = types.str;
      default = "rose_pine_moon";
      description = "Built-in Helix theme (the Neovim colorscheme is rose-pine-moon)";
    };
    linting.enable = mkEnableOption "linters as diagnostics, through efm-langserver" // {
      default = true;
    };
    defaultEditor = mkEnableOption "set Helix as the default editor";
  };

  config = mkIf cfg.enable {
    home.sessionVariables = mkIf cfg.defaultEditor {
      EDITOR = "hx";
    };
    programs.helix = {
      enable = true;
      inherit (cfg) package;
      # Helix-only helpers.  The language servers, formatters and linters which
      # Neovim shares are installed by `home/modules/neovim/languages`.
      extraPackages = [
        pkgs.golangci-lint-langserver
      ]
      ++ lib.optional cfg.linting.enable pkgs.efm-langserver;

      settings = {
        inherit (cfg) theme;

        keys.normal = {
          space.L = ":toggle-option line-number relative absolute";
          space.c.F = ":toggle-option auto-format";
        };

        editor = {
          auto-format = true;
          lsp.display-inlay-hints = true;
          line-number = "relative";

          # Statusline — mirrors the Neovim slimline layout as closely as Helix 25.07 allows.
          # Unmatchable Neovim pieces (accepted gaps, kept here for intent):
          #   - DevShell badge (dynamic env var + icon) — no custom elements / env access
          #   - Macro recording indicator (@register) — no such element
          #   - Attached LSP client names — only 'spinner' shows activity, not client list
          #   - Per-component highlights/bold — only global ui.statusline* + mode backgrounds
          #   - Per-component separators — single global separator only
          #   - Per-buffer hiding (alpha, snacks, Overseer) — statusline always shown
          statusline = {
            left = [
              "mode"
              "version-control"
              "workspace-diagnostics"
            ];
            center = [ "file-name" ];
            right = [
              "diagnostics"
              "selections"
              "position"
              "position-percentage"
              "file-type"
              "spinner"
            ];
            separator = "│";
            mode.normal = "NOR";
            mode.insert = "INS";
            mode.select = "SEL";
            diagnostics = [
              "warning"
              "error"
            ];
            workspace-diagnostics = [
              "warning"
              "error"
            ];
          };
          # Color the mode indicator per-mode (normal/insert/select backgrounds).
          # This is the only per-element styling Helix exposes for the statusline.
          color-modes = true;
          cursor-shape = {
            insert = "bar";
          };
        };
      };
      inherit languages;
    };

    xdg.configFile = queries;
  };
}
