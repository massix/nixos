{
  pkgs,
  ...
}:
{
  networking =
    let
      hostname = "mithrandir";
    in
    {
      computerName = "Mithrandir";
      hostName = hostname;
      localHostName = hostname;
    };

  massix.darwin-common = {
    iconStyle = "RegularAutomatic";
    tap-to-click = false;
    common-safari-extensions = true;

    dock = {
      position = "right";
      largeSize = 96;
      tileSize = 48;
    };
  };

  system.defaults.dock = {
    wvous-tl-corner = 2;
    wvous-tr-corner = 3;
  };

  environment.shells = [ pkgs.fish ];
  homebrew = {
    brews = [
      "anomalyco/tap/opencode-v2"
      "mlx-lm"
    ];
    casks = [
      "battle-net"
      "claude"
      "crmne/tap/spotifast"
      "ghostty"
      "google-drive"
      "iina"
      "iptvnator"
      "netnewswire"
      "onedrive"
      "opencode-desktop"
      "opendisplay"
      "proton-drive"
      "proton-mail"
      "proton-pass"
      "protonvpn"
      "sanesidebuttons"
      "shottr"
      "spotify"
      "steam"
      "stremio"
      "transmission"
      "whatsapp"
      "zed"
    ];
    masApps = {
      "Proton Pass for Safari" = 6502835663;
      "DaVinci Resolve" = 571213070;
    };
  };
  nix.package = pkgs.lix;
}
