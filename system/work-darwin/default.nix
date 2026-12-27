{
  config,
  pkgs,
  ...
}:
{
  age = {
    identityPaths = [ "/Users/${config.system.primaryUser}/.age/key.txt" ];
    secrets = {
      cloudflare-ca = {
        file = ./secrets/cloudflare-cr.crt.age;
        mode = "0644";
      };

    };
  };

  massix.darwin-common = {
    dark-mode = false;
    iconStyle = "RegularAutomatic";
    tap-to-click = false;
    common-safari-extensions = true;
    dock = {
      tileSize = 48;
      position = "right";
      largeSize = 96;
    };
  };

  homebrew = {
    brews = [
      "anomalyco/tap/opencode-v2"
      "mlx-lm"
    ];
    casks = [
      "antinote"
      "bitwarden"
      "claude"
      "front"
      "ghostty"
      "macpass"
      "netnewswire"
      "opencode-desktop"
      "opendisplay"
      "proton-pass"
      "sanesidebuttons"
      "shottr"
      "spotify"
      "whatsapp"
      "zed"
    ];
    masApps = {
      # INFO: these are needed because the company's policies keep reinstalling them
      "Pages" = 361309726;
      "Keynote" = 361285480;
      "Numbers" = 361304891;
    };
  };
  nix.settings.ssl-cert-file = "/etc/ssl/certs/combined-ca-bundle.crt";
  nix.package = pkgs.lix;
  system.activationScripts.postActivation = {
    text = ''
      echo "Merging cacert + WARP root CA..." >&2
      for i in $(seq 1 5); do
        echo "Waiting $i"
        if [ -s "${config.age.secrets.cloudflare-ca.path}" ]; then
          break
        fi
        sleep 1
      done
      if [ ! -s "${config.age.secrets.cloudflare-ca.path}" ]; then
        echo "WARNING: agenix secret not present after 30s, bundle will be incomplete" >&2
      fi
      cat ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt "${config.age.secrets.cloudflare-ca.path}" > /etc/ssl/certs/combined-ca-bundle.crt
      chmod 644 /etc/ssl/certs/combined-ca-bundle.crt
    '';
  };
}
