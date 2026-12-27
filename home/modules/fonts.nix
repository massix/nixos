{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.massix.fonts;
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;
in
{
  options.massix.fonts = {
    enable = mkEnableOption "Enable fonts handling";
    typefonts = mkEnableOption "install typeface fonts" // {
      default = true;
    };
    monospace = mkEnableOption "install monospace fonts" // {
      default = true;
    };

    families.extra = mkOption {
      type = types.listOf types.package;
      default = [ ];
      description = "Extra fonts to be installed";
      example = [ "pkgs.proggyfonts" ];
    };

    families.exclude = mkOption {
      type = types.listOf types.package;
      default = [ ];
      description = "Fonts to exclude from the installed set (per-host opt-outs)";
      example = [ "pkgs.noto-fonts-color-emoji" ];
    };
  };

  config =
    let
      orEmpty = cond: fonts: if cond then fonts else [ ];
      monospace-fonts = orEmpty cfg.monospace (
        with pkgs;
        [
          liberation_ttf
          fira-code
          fira-code-symbols
          nerd-fonts.symbols-only
        ]
      );
      typeface-fonts = orEmpty cfg.typefonts (
        with pkgs;
        [
          open-sans
          libertine
          google-fonts
          noto-fonts
          noto-fonts-cjk-sans
          noto-fonts-color-emoji
        ]
      );
      default-fonts = [ ];
    in
    mkIf cfg.enable {
      fonts.fontconfig.enable = true;
      home.packages = lib.subtractLists cfg.families.exclude (
        default-fonts ++ monospace-fonts ++ typeface-fonts ++ cfg.families.extra
      );
    };
}
