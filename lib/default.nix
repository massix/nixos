{
  home-manager,
  nixpkgs,
  homeage,
  nix-darwin,
  ...
}:
{
  mkHome =
    {
      inputs,
      pkgs,
      stateVersion,
      username,
      system,
      extraModules ? [ ],
    }:
    home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      extraSpecialArgs = {
        inherit
          inputs
          stateVersion
          username
          system
          ;
      };

      modules =
        let
          inherit (pkgs.stdenv) isDarwin;
          homeDirectory = if isDarwin then "/Users/${username}" else "/home/${username}";
          # x86_64-darwin was removed from nixpkgs-unstable; use the pinned
          # nixos-26.05 input so nixPath resolves to a working package set.
          pkgset = if system == "x86_64-darwin" then inputs.pinned else inputs.nixpkgs;
        in
        [
          # The following is true for all users
          ({ config, ... }: {
            nix = {
              nixPath = [ "nixpkgs=${pkgset}" ];
              settings = {
                experimental-features = [
                  "nix-command"
                  "flakes"
                ];
                keep-outputs = true;
                keep-derivations = true;
                warn-dirty = true;
              };
              registry = {
                nixpkgs = {
                  from = {
                    id = "nixpkgs";
                    type = "indirect";
                  };
                  to = {
                    owner = "nixos";
                    repo = "nixpkgs";
                    type = "github";
                  };
                };
              };

              package = pkgs.lix;
            };
            home = {
              inherit username homeDirectory stateVersion;
              activation.report-changes = config.lib.dag.entryAnywhere ''
                [[ -d "$oldGenPath" ]] && ${pkgs.nvd}/bin/nvd diff $oldGenPath $newGenPath
              '';
            };

            # Fish is the interactive shell everywhere; the other shells are
            # disabled globally so no module has to care about them.
            programs.bash.enable = false;
            programs.zsh.enable = false;

            homeage = {
              pkg = pkgs.rage;
              identityPaths = [ "${homeDirectory}/.age/key.txt" ];
              mount = if isDarwin then "${homeDirectory}/secrets" else "/run/user/$UID/secrets";
              installationType = if isDarwin then "activation" else "systemd";
            };
          })
          homeage.homeManagerModules.homeage
          ../home/modules/secrets
          ../home/modules/neovim
          ../home/modules/helix
          ../home/modules/zed-editor
          ../home/modules/cli-tools.nix
          ../home/modules/fish.nix
          ../home/modules/zshenv.nix
          ../home/modules/fonts.nix
          ../home/modules/git.nix
          ../home/modules/devops.nix
          ../home/modules/firefox.nix
          ../home/modules/ghostty.nix
          ../home/modules/opencode
          ../home/modules/claude-code
          ../home/modules/gleeter.nix
        ]
        ++ extraModules;
    };

  # Shared nix-darwin factory: every darwin host gets the common module plus
  # its own extraModules.  The hackintosh (x86_64-darwin) passes a different
  # darwin flake since it needs the pinned nix-darwin release.  The formal is
  # named "darwin" (not "nix-darwin") because a self-named default would
  # shadow the outer binding and recurse infinitely.
  mkNixDarwin =
    {
      darwin ? nix-darwin,
      pkgs,
      stateVersion,
      system,
      primaryUser,
      extraModules ? [ ],
    }:
    darwin.lib.darwinSystem {
      inherit pkgs system;
      modules = [
        {
          system.primaryUser = primaryUser;
          system.stateVersion = stateVersion;
        }
        ../system/modules/darwin-common
      ]
      ++ extraModules;
    };

  mkSystem =
    {
      pkgs,
      stateVersion,
      system,
      extraModules ? [ ],
    }:
    nixpkgs.lib.nixosSystem {
      inherit pkgs system;
      specialArgs = { inherit stateVersion; };
      modules = [
        # This nix configuration applies to all systems
        {
          nix = {
            gc.automatic = true;
            gc.options = "--delete-older-than 10d";
            optimise.automatic = true;
            settings = {
              auto-optimise-store = true;
              experimental-features = [
                "nix-command"
                "flakes"
              ];
              keep-outputs = true;
              keep-derivations = true;
              warn-dirty = true;
              trusted-users = [
                "root"
                "massi"
                "mgengarelli"
              ];
              trusted-public-keys = [
                "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
                "surface-zen.cachix.org-1:8OXCpyGHk4UL+BDkgJYW1bGf/ULbNGKLiBjaTELJwaQ="
                "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
              ];
              substituters = [
                "https://nix-community.cachix.org"
                "https://surface-zen.cachix.org"
                "https://cache.nixos.org"
              ];
            };
          };
        }
      ]
      ++ extraModules;
    };
}
