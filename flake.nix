{
  description = "Gig's nix config";

  inputs = {
    #################### Official NixOS and HM Package Sources ####################
    # Stable
    # nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    # Gigpkgs Version
    # Uses the `git+https` fetcher (not `github:`) so branch-ref resolution
    # goes through `git ls-remote` instead of the GitHub REST API — the
    # `github:` fetcher hits the unauthenticated 60 req/hr API rate limit
    # when resolving a branch name to a commit, which starved `fupdate`.
    nixpkgs.url = "git+https://github.com/gignsky/gigpkgs?ref=gigos-2605";
    # Local
    # nixpkgs.url = "git+file:///home/gig/local_repos/gigpkgs";
    # Unstable
    nixpkgs-unstable.url = "git+https://github.com/gignsky/gigpkgs?ref=gigos-unstable";
    # Local
    # nixpkgs-local.url = "git+file:///home/gig/local_repos/gigpkgs";

    # Home manager
    home-manager.follows = "nixpkgs/home-manager";

    # wsl stuff
    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # nixos-hardware, to fix hardware issues and firmware for specific machines
    nixos-hardware.url = "github:nixos/nixos-hardware";

    #################### Utilities ####################
    # Dev tools
    # treefmt-nix.url = "github:numtide/treefmt-nix";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Secrets management
    sops-nix = {
      url = "github:mic92/sops-nix/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Pre-commit hooks for managing Git hooks declaratively
    pre-commit-hooks = {
      # url = "github:cachix/git-hooks.nix/46d55f0aeb1d567a78223e69729734f3dca25a85";
      follows = "nixpkgs/pre-commit-hooks";
      # url = "github:cachix/git-hooks.nix";
      # inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-cli = {
      url = "github:nix-community/nixos-cli";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Star Citizen: RSI Launcher + wine-astral + LUG kernel limits
    # (consumed by hosts/common/optional/star-citizen.nix).
    # Deliberately NOT following our nixpkgs: the packages must be built against
    # nix-citizen's own locked nixpkgs to be substitutable from
    # nix-citizen.cachix.org -- wine-astral is a multi-hour local build otherwise.
    nix-citizen.url = "github:LovingMelody/nix-citizen";

    #################### Personal Repositories ####################

    # Private secrets repo.  See ./docs/secretsmgmt.md
    # Authenticate via ssh and use shallow clone
    nix-secrets = {
      url = "git+ssh://git@github.com/gignsky/nix-secrets.git?ref=main&shallow=1";
      # url = "git+file:///home/gig/nix-secrets/";
      flake = false;
    };

    # private repo with fancy fonts
    fancy-fonts = {
      url = "git+ssh://git@github.com/gignsky/fancy-fonts.git";
      inputs.gigdot.follows = ""; # Break circular dependency - use current flake
    };

    # Recursive tarballs
    wrapd = {
      url = "github:gignsky/wrapd";
      inputs.dotfiles.follows = ""; # Break circular dependency - use current flake

    };

    avec-moi.url = "github:gignsky/avecmoi";

    # Discord voice-call recorder/transcriber, run as a container on spacedock
    scribbydascribe = {
      url = "github:gignsky/scribbydascribe/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Ripae — org commodity-run ledger (axum/sqlx, SQLite), run as a container
    # on spacedock. See containers/services/ripae.nix. The repo's trunk branch
    # is `master` (not `main`), per gignsky/ripae's own convention.
    ripae = {
      url = "github:gignsky/ripae/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # kottonmouthband.com keeper image (private repo, so ssh like nix-secrets).
    # See containers/services/kottonmouth-keeper.nix.
    kottonmouth = {
      url = "git+ssh://git@github.com/gignsky/kottonmouth.git?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Christina's site (private repo, so ssh like kottonmouth). Follows
    # `master`, updated by hand (`nix flake update christina-website`) once a
    # roll is promoted, like kottonmouth's `main`. Serves the main keeper image
    # (containers/services/christina/christina-keeper.nix) and
    # scripts/instagram-auth-server.mjs (hosts/spacedock/christina-auth.nix).
    christina-website = {
      url = "git+ssh://git@github.com/gignsky/christina-website.git?ref=master&lfs=1";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Ready Room — the ship's Computer, run as a service on spacedock
    # (hosts/spacedock/ready-room.nix). Private repo, so ssh like kottonmouth;
    # its trunk is `master`. Its nixpkgs is NOT made to follow the fleet's: the
    # Python core needs fastembed and claude-agent-sdk from gigpkgs-unstable.
    ready-room.url = "git+ssh://git@github.com/gignsky/ready-room.git?ref=master";

    # living-world — the game, run as a service on spacedock
    # (hosts/spacedock/living-world.nix). Public repo, https. Pinned by rev to
    # the readiness roll's head (roll/10-1218-readiness); to move it, edit the
    # rev and run `nix flake update living-world`. Its nixpkgs is its own
    # (gigpkgs-unstable), as ready-room's.
    living-world.url = "git+https://github.com/gignsky/living-world.git?ref=roll/10-1218-readiness&rev=bc7834cff99e194a5d1ea3f76e796d8ee5a5bee4";

    # Column & Coin (private repo, so ssh like christina-website). Provides
    # nixosModules.cc-signup, the signup server behind the coming soon page's
    # notify form; see hosts/spacedock/column-and-coin-signup.nix. Follows
    # `master`, updated by hand (`nix flake update column-and-coin`) once a
    # roll is promoted there.
    column-and-coin = {
      url = "git+ssh://git@github.com/gignsky/column-and-coin.git?ref=master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Spaceweed Inc. coop ledger TUI (private repo, so ssh). Installed via
    # home/gig/common/optional/spaceweed.nix, which wraps it with annex
    # pull/commit/push. Doesn't follow our nixpkgs: it pins its own unstable
    # for the Rust toolchain. Update with `nix flake update spaceweed-inc`.
    spaceweed-inc.url = "git+ssh://git@github.com/gignsky/spaceweed-inc.git?ref=master";

    # No `rolling` input for the dev keepers: their image is built and loaded at
    # runtime by kottonmouth-/christina-rolling-deploy.service (hosts/spacedock/
    # github-runner.nix), so beta deploys never rebuild the system.

    # # tax-matrix - currently on develop branch
    # tax-matrix = {
    #   url = "github:gignsky/tax-matrix/develop";
    #   inputs = {
    #     gigdot.follows = ""; # Break circular dependency
    #   };
    # };

    # ccc = {
    #   url = "github:gignsky/credit-card-convenience";
    #   inputs = {
    #     gigdot.follows = ""; # Break circular dependency
    #   };
    # };

    # nufetch.url = "github:gignsky/nufetch";

    #################### Lesser-Used Utilities ####################

    # nixos-anywhere.url = "github:nix-community/nixos-anywhere";

    # Nix Sweep, a nix store tool -- need to package it
    nix-sweep.url = "github:jzbor/nix-sweep";

    # Flake Utils (used internally by some other utilities and locked to this one version for sanities sake)
    # flake-utils.url = "github:numtide/flake-utils";

    vscode-server.url = "github:nix-community/nixos-vscode-server";

    # flake-iter.url = "github:determinatesystems/flake-iter";

    # Reenable to get aliases working again
    git-aliases = {
      url = "github:KamilKleina/git-aliases.nu";
      flake = false;
    };

  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      ...
    }@inputs:
    let
      inherit (self) outputs;
      # Switched from `inputs.gigpkgs.lib` to `inputs.nixpkgs.lib` with the swap to native `gigpkgs`
      # as `nixpkgs` -- TODO remove this comment later should everything work out (07/20/2026)
      inherit (inputs.nixpkgs) lib;
      hmLib = lib.extend (_: _: { inherit (inputs.home-manager.lib) hm; });
      system = "x86_64-linux";
      # forAllSystems = nixpkgs.lib.genAttrs [
      #   "x86_64-linux"
      #   "aarch64-linux"
      #   "i686-linux"
      #   "aarch64-darwin"
      #   "x86_64-darwin"
      # ];
      configVars = import ./vars { inherit inputs lib; };
      configLib = import ./lib { inherit lib; };
      specialArgs = {
        inherit
          inputs
          outputs
          nixpkgs
          configVars
          configLib
          lib
          ;
      };
      # Switched from `inputs.gigpkgs.*` to `inputs.nixpkgs.*` with the swap to native `gigpkgs`
      # as `nixpkgs` -- TODO remove this comment later should everything work out (07/20/2026)
      customPkgs = import ./pkgs { pkgs = inputs.nixpkgs.legacyPackages.${system}; };
      pkgs = inputs.nixpkgs.legacyPackages.${system} // customPkgs;
      # unstable = inputs.nixpkgs-unstable.legacyPackages.${system};
    in
    {
      # NixOS configuration entrypoint
      # Available through 'nixos-rebuild --flake .#your-hostname'
      nixosConfigurations = {
        # WSL configuration entrypoint - name can not be changed from nixos without some extra work TODO
        wsl = nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = specialArgs // {
            # inherit inputs;
            # remove me when updateing to 26.05
            inputs = inputs // {
              nixpkgs = inputs.nixpkgs-unstable;
              # sops-nix = inputs.unstable-sops;
              # home-manager = inputs.unstable-home-manager;
            };
            configVars = configVars // {
              uid = 1000; # WSL compatibility
              guid = 1000; # Keep gig group as 1000, not 100
            };
          };
          modules = [
            inputs.vscode-server.nixosModules.default
            (_: { services.vscode-server.enable = true; })
            inputs.nixos-wsl.nixosModules.default
            {
              system.stateVersion = "24.05";
              wsl.enable = true;
              # wsl.nativeSystemd = true;
            }
            # Activate this if you want home-manager as a module of the system, maybe enable this for vm's or minimal system, idk. #TODO
            # home-manager.nixosModules.home-manager {
            #   home-manager.extraSpecialArgs = specialArgs;
            # }
            ./hosts/wsl
            inputs.nixos-cli.nixosModules.nixos-cli
          ];
        };

        # Merlin configuration entrypoint
        # Using unstable to access virtualisation.credentials for VM secrets testing
        # Will move to 26.05 stable when released (~May 2026) # MOVED on 2026-09-15
        # merlin = inputs.nixpkgs-unstable.lib.nixosSystem {
        merlin = inputs.nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = specialArgs // {
            inherit inputs;
            # remove me when updateing to 26.05
            # # Override inputs for Merlin to use unstable as primary nixpkgs
            # inputs = inputs // {
            #   nixpkgs = inputs.nixpkgs-unstable;
            #   sops-nix = inputs.unstable-sops;
            #   home-manager = inputs.unstable-home-manager;
            # };
          };
          modules = [
            # Activate this if you want home-manager as a module of the system, maybe enable this for vm's or minimal system, idk. #TODO
            # home-manager.nixosModules.home-manager {
            #   home-manager.extraSpecialArgs = specialArgs;
            # }
            ./hosts/merlin
            inputs.nixos-cli.nixosModules.nixos-cli

            # https://github.com/NixOS/nixos-hardware/tree/master/framework/16-inch/7040-amd
            inputs.nixos-hardware.nixosModules.framework-16-7040-amd
          ];
        };

        ganoslal = nixpkgs.lib.nixosSystem {
          inherit system specialArgs;
          # > Our main nixos configuration file <
          modules = [
            # home-manager.nixosModules.home-manager
            # {
            #   home-manager.extraSpecialArgs = specialArgs;
            # }
            ./hosts/ganoslal
            inputs.nixos-cli.nixosModules.nixos-cli
          ];
        };

        # Spacedock — repurposed from the standalone dot-spacedock flake
        # (dotfiles#14). Legacy-BIOS box; bootloader/hardware in hosts/spacedock.
        # Rides the fleet `nixpkgs` (already the gigos-2605 gigpkgs channel).
        spacedock = nixpkgs.lib.nixosSystem {
          inherit system specialArgs;
          modules = [
            ./hosts/spacedock
            inputs.nixos-cli.nixosModules.nixos-cli
            # gigpkgs container engine → `gigpkgs.containers.*`. `nixpkgs` is the
            # gigos-2605 gigpkgs channel, which exposes this once gigpkgs#20 is
            # on master and the channel branch is regenerated.
            inputs.nixpkgs.nixosModules.containers
          ];
        };
      };

      # Standalone home-manager configuration entrypoint
      # Available through 'home-manager --flake .#your-username@your-hostname'
      homeConfigurations = {
        # ganoslalWSL
        "gig@wsl" = home-manager.lib.homeManagerConfiguration {
          inherit pkgs; # Home-manager requires 'pkgs' instance
          extraSpecialArgs = {
            inherit
              inputs
              outputs
              configLib
              system
              ;
            lib = hmLib;
            overlays = import ./overlays { inherit inputs; };
            hostname = "wsl";
            # flakeRoot = self;
          };
          # > Our main home-manager configuration file <
          modules = [ ./home/gig/wsl.nix ];
          # config = {
          #   isWSL = true;
          # };
        };

        # spacedock - unused with spacedock having a wsl instance
        "gig@spacedock" = home-manager.lib.homeManagerConfiguration {
          inherit pkgs; # Home-manager requires 'pkgs' instance
          extraSpecialArgs = {
            inherit
              inputs
              outputs
              configLib
              system
              ;
            lib = hmLib;
            overlays = import ./overlays { inherit inputs; };
            hostname = "spacedock";
            # flakeRoot = self;
          };
          # > Our main home-manager configuration file <
          modules = [ ./home/gig/spacedock.nix ];
        };

        # merlin - unused with merlin having a wsl instance
        "gig@merlin" = home-manager.lib.homeManagerConfiguration {
          inherit pkgs; # Home-manager requires 'pkgs' instance
          extraSpecialArgs = {
            inherit
              inputs
              outputs
              configLib
              system
              ;
            lib = hmLib;
            overlays = import ./overlays { inherit inputs; };
            hostname = "merlin";
          };
          # > Our main home-manager configuration file <
          modules = [ ./home/gig/merlin.nix ];
        };

        # ganoslal - unused with ganoslal having a wsl instance
        "gig@ganoslal" = home-manager.lib.homeManagerConfiguration {
          inherit pkgs; # Home-manager requires 'pkgs' instance
          extraSpecialArgs = {
            inherit
              inputs
              outputs
              configLib
              system
              ;
            lib = hmLib;
            overlays = import ./overlays { inherit inputs; };
            hostname = "ganoslal";
          };
          # > Our main home-manager configuration file <
          modules = [ ./home/gig/ganoslal.nix ];
        };
      };

      # Custom packages to be shared or upstreamed.
      # packages = forAllSystems (
      #   system:
      #   let
      #     pkgs = nixpkgs.legacyPackages.${system};
      #   in
      #   import ./pkgs { inherit pkgs; }
      # );
      # nixosModules = { inherit (import ./modules/nixos); };

      packages.${system} = import ./pkgs { inherit pkgs; };

      # Reusable NixOS modules (candidates for upstreaming to gigpkgs).
      nixosModules.binary-cache = ./modules/nixos/binary-cache;

      # Custom modifications/overrides to upstream packages.
      overlays = import ./overlays { inherit inputs; };

      # Home Manager modules that can be imported by other flakes
      # homeModules = {
      #   gig-spacedock =
      #     { ... }:
      #     {
      #       imports = [
      #         ./home/gig/spacedock.nix
      #       ];
      #       # Provide the flakeRoot and other args through _module.args
      #       _module.args = {
      #         flakeRoot = ./.; # Use the source path directly
      #         # Pass overlays directly instead of outputs to avoid circular reference
      #         overlays = import ./overlays { inherit inputs; };
      #       };
      #     };
      #   gig-base =
      #     { ... }:
      #     {
      #       imports = [
      #         ./home/gig/home.nix
      #       ];
      #       # Provide the flakeRoot and other args through _module.args
      #       _module.args = {
      #         flakeRoot = ./.; # Use the source path directly
      #         # Pass overlays directly instead of outputs to avoid circular reference
      #         overlays = import ./overlays { inherit inputs; };
      #       };
      #     };
      #
      #   # Common modules that can be imported individually
      #   core =
      #     { ... }:
      #     {
      #       imports = [
      #         (import ./home/gig/common/core { flakeRoot = self; })
      #       ];
      #     };
      #   optional =
      #     { ... }:
      #     {
      #       imports = [
      #         (import ./home/gig/common/optional { flakeRoot = self; })
      #       ];
      #     };
      # };
      #
      # # Alternative naming that's more standard for Home Manager flakes
      # homeManagerModules = self.homeModules;

      checks.${system} = import ./checks {
        inherit
          self
          pkgs
          lib
          ;
      };

      # Pre-commit check configuration - manual execution, not part of flake check
      pre-commit-check = inputs.pre-commit-hooks.lib.${system}.run {
        src = ./.;
        hooks = {
          nixfmt = {
            enable = true;
            excludes = [
              ".*/hardware-configuration\\.nix$" # Exclude autogenerated files
            ];
          };
          statix = {
            enable = true;
          };
          deadnix = {
            enable = true;
            excludes = [
              "home/gig/common/optional/starship.nix"
              "hosts/common/users/gig/default.nix"
            ];
          };
          shellcheck = {
            enable = false;
            excludes = [
              "scripts/scotty-logging-lib.sh"
            ];
          };
          markdownlint = {
            enable = false;
          };
          yamllint = {
            enable = true;
            excludes = [
              ".github/workflows/flake-check.yml"
            ];
          };
          end-of-file-fixer = {
            enable = true;
          };

          # Scotty's Engineering Logging Hooks
          scotty-post-commit-log = {
            enable = false; # Disabled - Manual logging preferred for reliability
            name = "scotty-post-commit-log";
            entry = "${pkgs.bash}/bin/bash";
            always_run = true;
            args = [
              "-c"
              ''
                echo "ℹ️  Scotty's automatic logging is disabled"
                echo "💡 Use 'just log-commit' for manual engineering logs"
                exit 0
              ''
            ];
            stages = [ "post-commit" ];
            verbose = true;
          };

          scotty-pre-push-log = {
            enable = false; # Disabled: Captain needs push flexibility across machines
            name = "scotty-pre-push-log";
            entry = "${pkgs.bash}/bin/bash";
            always_run = true; # Critical: Run even when no files to check
            args = [
              "-c"
              ''
                # Source Scotty's logging library
                source "${./scripts/scotty-logging-lib.sh}"

                # Log the push preparation
                current_branch=$(git branch --show-current)
                scotty_log_event "git-push-prep" "Preparing to push branch: $current_branch"
              ''
            ];
            stages = [ "pre-push" ];
            verbose = true;
          };
        };
      };

      # Shell configured with packages that are typically only needed when working on or with nix-config.
      devShells.${system}.default = pkgs.mkShell {
        NIX_CONFIG = "extra-experimental-features = nix-command flakes ";

        # Don't auto-include pre-commit packages - manual setup like spacedock

        nativeBuildInputs = builtins.attrValues {
          inherit (pkgs)
            git
            pre-commit # Manual pre-commit setup
            lolcat
            nixfmt
            nil
            age
            ssh-to-age
            sops
            home-manager
            just
            lazygit
            statix
            deadnix
            nix
            fzf
            # personal packages
            quick-results
            upjust
            locker
            #necessary for bootstrapping
            ripgrep
            roll-flow
            ;
          #unstable packages
          # inherit (unstable) roll-flow;
        };

        shellHook = ''
          ${self.pre-commit-check.shellHook}

          echo "Welcome to the dotfiles devShell" | ${pkgs.lolcat}/bin/lolcat
          # echo "  • roll-flow (rf) available for workflow management"
          gignews
        '';
      };
      # import ./shell.nix { inherit pkgs; };

      # TODO change this to something that has better looking output rules
      # Nix formatter available through 'nix fmt' https://nix-community.github.io/nixpkgs-fmt
      formatter.${system} = pkgs.nixpkgs-fmt;
    };
}
