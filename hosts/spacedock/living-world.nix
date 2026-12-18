# living-world — the game service (gignsky/living-world): the save (SQLite),
# the page on 8787 and the MCP face on 8788, run from the nix-built binary of
# the `living-world` flake input. Pattern of ready-room.nix.
#
# Hosting, option 2 (Scotty's report of 14 Dec 2026, design b):
#   * the page (8787) is on the LAN only: the firewall opens it, the tunnel
#     never names it, no DNS record points at it;
#   * the MCP face (8788) stays on loopback; the cloudflared tunnel reaches it
#     and routes a hostname to that port alone, so a claude.ai connector can
#     sign in (OAuth) from outside the house.
# Option 1 is the same module with the public block off:
#     services.living-world.publicMcp.enable = false;
# (the MCP face then stays on loopback, the OAuth door is not configured, no
# ingress and so no DNS record). The block is the single `lib.mkIf cfg.publicMcp.enable`
# below plus its option; nothing else depends on it.
#
# The tunnel hostname's proxied CNAME is upserted on every switch by giglab-dns
# (hosts/spacedock/cloudflare-dns.nix), derived from the merged ingress: no
# edit there is needed.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.living-world;
  tunnelId = "1a878786-561d-427c-90cd-358f1b82aea4";
  stateDir = "/var/lib/living-world";

  # Flip once the secrets sit in nix-secrets (`just sops`), owned by the
  # service user (living-world):
  #   living-world:
  #     oauth-passphrase: <the phrase Lord Gig types on the sign-in page>
  # Until then the service is declared but not enabled, so the host still
  # evaluates and builds.
  haveSecrets = false;

  # Optional: feature requests (the player's words become a work order on the
  # Ready Room, through its door). Flip once this sits in nix-secrets:
  #   living-world:
  #     room-token: <the Ready Room door token, the one ready-room/door-token holds>
  # That token opens the whole door, not only `wake`: guard it.
  haveRoomToken = false;

  secret = name: config.sops.secrets."living-world/${name}".path;

  settingsFormat = pkgs.formats.toml { };
  settings = {
    web_bind = "0.0.0.0:${toString cfg.webPort}";
    mcp_bind = "127.0.0.1:${toString cfg.mcpPort}";
    db_path = "${stateDir}/living-world.sqlite";
    snapshot_path = "${stateDir}/living-world.snapshot.json";
    narrator.kind = cfg.narrator;
  }
  // lib.optionalAttrs (cfg.assetsDir != null) { assets_dir = cfg.assetsDir; }
  // lib.optionalAttrs cfg.publicMcp.enable {
    oauth = {
      public_url = "https://${cfg.publicMcp.hostname}";
      passphrase_file = secret "oauth-passphrase";
      db_path = "${stateDir}/living-world-oauth.sqlite";
    };
  }
  // lib.optionalAttrs cfg.featureRequests.enable {
    feature_requests = {
      enabled = true;
      door_url = "http://127.0.0.1:7474/mcp";
      token_file = secret "room-token";
      crewman = "scotty";
    };
  };
  configFile = settingsFormat.generate "living-world.toml" settings;
in
{
  options.services.living-world = {
    enable = lib.mkEnableOption "the living-world game service";
    package = lib.mkOption {
      type = lib.types.package;
      default = inputs.living-world.packages.${pkgs.stdenv.hostPlatform.system}.default;
      description = "The nix-built binary, from the living-world flake input.";
    };
    webPort = lib.mkOption {
      type = lib.types.port;
      default = 8787;
    };
    mcpPort = lib.mkOption {
      type = lib.types.port;
      default = 8788;
    };
    narrator = lib.mkOption {
      type = lib.types.enum [
        "canned"
        "claude"
        "claude_code"
        "chat"
      ];
      default = "chat";
      description = ''
        "chat": narrated from a Claude chat through the MCP face (the claude.ai
        connector). "claude_code" would need the claude CLI signed in as the
        service user, "claude" an API key; neither is set up here.
      '';
    };
    assetsDir = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        The wardrobe's art: a folder of zip files read in place. The flake
        input carries no art (the zips are git-lfs and not in the build), so
        copy asset-zips/ to the box (e.g. into ${stateDir}/asset-zips) and set this.
      '';
    };
    publicMcp = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Option 2: route a tunnel hostname to the MCP port alone and open the
          OAuth door on it. Off is option 1: MCP on loopback only, no ingress, no DNS.
        '';
      };
      hostname = lib.mkOption {
        type = lib.types.str;
        default = "living-world.giglab.dev";
      };
    };
    featureRequests.enable = lib.mkEnableOption "feature requests through the Ready Room's door (needs the room-token secret)";
  };

  config = lib.mkMerge [
    { services.living-world.enable = lib.mkDefault haveSecrets; }
    {
      services.living-world.featureRequests.enable = lib.mkDefault (haveSecrets && haveRoomToken);
    }

    (lib.mkIf cfg.enable {
      users.users.living-world = {
        isSystemUser = true;
        group = "living-world";
      };
      users.groups.living-world = { };

      sops.secrets =
        lib.optionalAttrs cfg.publicMcp.enable {
          "living-world/oauth-passphrase".owner = "living-world";
        }
        // lib.optionalAttrs cfg.featureRequests.enable {
          "living-world/room-token".owner = "living-world";
        };

      systemd.services.living-world = {
        description = "living-world: the save, the page and the MCP face";
        wantedBy = [ "multi-user.target" ];
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        serviceConfig = {
          ExecStart = "${lib.getExe cfg.package} --config ${configFile}";
          User = "living-world";
          Group = "living-world";
          # The save lives here and nowhere else the unit can write.
          StateDirectory = "living-world";
          StateDirectoryMode = "0750";
          WorkingDirectory = stateDir;
          Restart = "on-failure";
          RestartSec = 5;
          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
        };
      };

      # The page on the LAN only. Do not forward it on the router.
      networking.firewall.allowedTCPPorts = [ cfg.webPort ];
    })

    # ── Public MCP ingress (option 2). The one separable piece: leave
    # `services.living-world.publicMcp.enable = false` for option 1. ──
    (lib.mkIf (cfg.enable && cfg.publicMcp.enable) {
      # Same tunnel as ready-room.nix (NixOS merges the ingress across files).
      # Only the MCP port: the page is never named here.
      services.cloudflared.tunnels.${tunnelId}.ingress.${cfg.publicMcp.hostname} = {
        service = "http://127.0.0.1:${toString cfg.mcpPort}";
      };
    })
  ];
}
