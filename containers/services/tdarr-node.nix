# Tdarr transcode node(s), run as podman containers under systemd.
#
# Option module: importing it does nothing until a host sets
# `gig.tdarrNode.enable`. spacedock gets it through containers/services/
# (settings in hosts/spacedock/default.nix); ganoslal imports this file
# directly (settings in hosts/ganoslal/tdarr.nix).
#
# Every node joins `tdarr.target`, so on any host:
#   just tdarr-on / tdarr-off      start / stop every node on this host
#   just tdarr-pause / tdarr-resume  freeze / thaw them (needs pauseControl)
#   just tdarr-status              what's running, paused, and why
# Use those (or systemctl on the units) rather than bare `podman stop`, so
# systemd's view and podman's stay in step.
#
# Needs the CIFS share credentials at /etc/samba/cifs-creds (sops-nix, see
# hosts/common/core/samba.nix) and the Tdarr server at `serverIP`.
#
# GPU kinds:
#   vaapi   AMD/Intel via /dev/dri (spacedock's Polaris card). No special
#           runtime: pass the whole /dev/dri tree and grant the host's numeric
#           render+video GIDs (NixOS: render=303, video=26, NOT Ubuntu's 44/104)
#           so the container user can open renderD128.
#   nvidia  One NVIDIA card per node, named by `nvidiaDevice`, e.g.
#           "nvidia.com/gpu=GPU-<uuid>". One card per node keeps Tdarr's GPU
#           worker limits per card, and lets each card yield on its own.
#           The container gets EVERY card through CDI (nvidia.com/gpu=all) and
#           is pinned to its own with CUDA_VISIBLE_DEVICES=<uuid>. Mounting the
#           single CDI device instead breaks NVENC for any card that isn't
#           /dev/nvidia0: CUDA comes up, but OpenEncodeSessionEx fails with
#           "unsupported device (2)" and Tdarr silently falls back to CPU.
{
  config,
  pkgs,
  lib,
  ...
}:
let
  inherit (lib)
    mkOption
    mkEnableOption
    mkIf
    types
    ;
  cfg = config.gig.tdarrNode;
  podman = lib.getExe config.virtualisation.podman.package;
  usesNvidia = lib.any (n: n.gpu == "nvidia") (lib.attrValues cfg.nodes);

  # "nvidia.com/gpu=GPU-<uuid>" -> "GPU-<uuid>", for CUDA_VISIBLE_DEVICES.
  nvidiaUuid = node: lib.removePrefix "nvidia.com/gpu=" node.nvidiaDevice;

  newMount = shareName: mountPoint: fqdm: uid: gid: {
    "${mountPoint}" = {
      device = "//${fqdm}/${shareName}";
      fsType = "cifs";
      options =
        let
          # this line prevents hanging on network split
          automount_opts = "x-systemd.automount,noauto,x-systemd.idle-timeout=60,x-systemd.device-timeout=5s,x-systemd.mount-timeout=5s";
          creds = "/etc/samba/cifs-creds";
        in
        [ "${automount_opts},credentials=${creds},uid=${uid},gid=${gid},vers=3.0" ];
    };
  };

  holdFile = "/run/tdarr-yield/hold";

  # Pauses a node's container (cgroup freezer: its ffmpeg jobs stop using the
  # CPU and GPU, but keep their place) while the hold file exists or, for a
  # node with yieldToGames, while a game is running. Thaws it once that has
  # been clear for `resumeAfter` seconds, so alt-tabbing out of a game or a
  # loading screen doesn't make it flap.
  yieldWatcher = pkgs.writeShellApplication {
    name = "tdarr-yield";
    runtimeInputs = [
      pkgs.procps
      pkgs.coreutils
    ];
    text = ''
      container="$1"
      watch_games="$2"
      interval=${toString cfg.pauseControl.interval}
      resume_after=${toString cfg.pauseControl.resumeAfter}
      patterns=(${lib.escapeShellArgs cfg.pauseControl.gamePatterns})

      should_yield() {
        if [[ -e ${holdFile} ]]; then
          reason="hold (just tdarr-pause)"
          return 0
        fi
        if [[ $watch_games == 1 ]]; then
          for p in "''${patterns[@]}"; do
            if pgrep -f -- "$p" >/dev/null; then
              reason="game running (matched '$p')"
              return 0
            fi
          done
        fi
        return 1
      }

      calm=0
      reason=""
      while true; do
        state=$(${podman} inspect --format '{{.State.Status}}' "$container" 2>/dev/null || echo missing)
        if should_yield; then
          calm=0
          if [[ $state == running ]]; then
            echo "$reason: pausing $container"
            ${podman} pause "$container" >/dev/null || echo "pause failed"
          fi
        elif [[ $state == paused ]]; then
          calm=$((calm + interval))
          if ((calm >= resume_after)); then
            echo "clear for ''${resume_after}s: resuming $container"
            ${podman} unpause "$container" >/dev/null || echo "unpause failed"
            calm=0
          fi
        fi
        sleep "$interval"
      done
    '';
  };

  nodeModule =
    { name, ... }:
    {
      options = {
        containerName = mkOption {
          type = types.str;
          default = "tdarr-node-${name}";
          description = "Container (and podman-<name>.service) name. The attr name is the Tdarr nodeName.";
        };
        stateDir = mkOption {
          type = types.str;
          default = "/var/lib/tdarr/${name}";
          description = "Host dir holding this node's configs/ and logs/.";
        };
        gpu = mkOption {
          type = types.enum [
            "none"
            "vaapi"
            "nvidia"
          ];
          default = "none";
        };
        nvidiaDevice = mkOption {
          type = types.nullOr types.str;
          default = null;
          example = "nvidia.com/gpu=GPU-dd9b90fa-4d4d-afe4-71f7-38f4745ef0ec";
          description = ''
            The card for gpu = "nvidia", as a CDI name carrying the GPU UUID
            (`nvidia-smi -L`). It selects the card via CUDA_VISIBLE_DEVICES;
            the container itself always receives nvidia.com/gpu=all.
          '';
        };
        yieldToGames = mkOption {
          type = types.bool;
          default = false;
          description = "Pause this node while a process matching pauseControl.gamePatterns runs.";
        };
      };
    };
in
{
  options.gig.tdarrNode = {
    enable = mkEnableOption "Tdarr transcode node containers";

    autoStart = mkOption {
      type = types.bool;
      default = true;
      description = "Start the nodes at boot. When false they are installed but only run after `just tdarr-on`.";
    };

    serverIP = mkOption {
      type = types.str;
      default = "192.168.51.3";
    };
    serverPort = mkOption {
      type = types.str;
      default = "30029";
    };

    nodes = mkOption {
      type = types.attrsOf (types.submodule nodeModule);
      default = { };
    };

    pauseControl = {
      enable = mkEnableOption "the per-node pause watcher (just tdarr-pause/resume, and yieldToGames)";
      gamePatterns = mkOption {
        type = types.listOf types.str;
        # Steam launches every game (native or Proton) under its `reaper` with
        # this in argv; Steam idling in the tray never matches.
        default = [
          "SteamLaunch AppId="
          "gamescope"
        ];
        description = "pgrep -f regexes; any match means a game is running.";
      };
      interval = mkOption {
        type = types.int;
        default = 5;
        description = "Seconds between checks.";
      };
      resumeAfter = mkOption {
        type = types.int;
        default = 60;
        description = "Seconds with no game (and no hold) before a paused node is resumed.";
      };
    };
  };

  config = mkIf cfg.enable {
    assertions = lib.concatLists (
      lib.mapAttrsToList (name: node: [
        {
          assertion = node.gpu == "nvidia" -> node.nvidiaDevice != null;
          message = "gig.tdarrNode.nodes.${name}: gpu = \"nvidia\" needs nvidiaDevice.";
        }
        {
          # An index ("nvidia.com/gpu=1") would not do: CUDA and nvidia-smi
          # may number the cards differently. Pin by UUID only.
          assertion =
            (node.gpu == "nvidia" && node.nvidiaDevice != null)
            -> lib.hasPrefix "GPU-" (nvidiaUuid node);
          message = "gig.tdarrNode.nodes.${name}: nvidiaDevice must name the card by UUID, e.g. \"nvidia.com/gpu=GPU-<uuid>\".";
        }
      ]) cfg.nodes
    );

    hardware.nvidia-container-toolkit.enable = mkIf usesNvidia true;

    systemd = {
      tmpfiles.rules =
        lib.concatMap (node: [
          "d ${node.stateDir}/configs 0755 root root -"
          "d ${node.stateDir}/logs 0755 root root -"
        ]) (lib.attrValues cfg.nodes)
        ++ lib.optional cfg.pauseControl.enable "d /run/tdarr-yield 0755 root root -";

      # One handle for every node on the host: starting the target starts them
      # all; stopping or restarting it reaches each through PartOf.
      targets.tdarr = {
        description = "Tdarr transcode nodes";
        wants = lib.mapAttrsToList (_: node: "podman-${node.containerName}.service") cfg.nodes;
        wantedBy = lib.optional cfg.autoStart "multi-user.target";
      };

      services = lib.mkMerge (
        lib.mapAttrsToList (
          name: node:
          let
            unit = "podman-${node.containerName}.service";
          in
          {
            "podman-${node.containerName}" = {
              partOf = [ "tdarr.target" ];
              # CDI spec has to exist before podman can resolve nvidia.com/gpu=…
              after = lib.optional (node.gpu == "nvidia") "nvidia-container-toolkit-cdi-generator.service";
              requires = lib.optional (node.gpu == "nvidia") "nvidia-container-toolkit-cdi-generator.service";
              # Transcoding is background work; never starve interactive use (same
              # rationale as the binary-cache builder's Nice/IOSchedulingClass in
              # modules/nixos/binary-cache/service.nix). The niceness is inherited
              # by conmon and everything in the container.
              serviceConfig = {
                Nice = 19;
                IOSchedulingClass = "idle";
              };
            };
          }
          // lib.optionalAttrs cfg.pauseControl.enable {
            "tdarr-yield-${name}" = {
              description = "Pause Tdarr node ${name} on hold${lib.optionalString node.yieldToGames " or while gaming"}";
              wantedBy = [ unit ];
              bindsTo = [ unit ];
              # Ordered after the container, so on shutdown this stops first and
              # thaws the container before podman tries to stop it.
              after = [ unit ];
              serviceConfig = {
                ExecStart = "${lib.getExe yieldWatcher} ${node.containerName} ${
                  if node.yieldToGames then "1" else "0"
                }";
                ExecStopPost = "-${podman} unpause ${node.containerName}";
                Restart = "on-failure";
              };
            };
          }
        ) cfg.nodes
      );
    };

    virtualisation.oci-containers.containers = lib.mapAttrs' (
      name: node:
      lib.nameValuePair node.containerName {
        image = "ghcr.io/haveagitgat/tdarr_node:latest";
        inherit (cfg) autoStart;
        environment = {
          TZ = "America/New_York";
          PUID = "1000";
          PGID = "1000";
          # UMASK_SET = 002;
          nodeName = name;
          inherit (cfg) serverIP serverPort;
          inContainer = "true";
          #ffmpegVersion=7;
          nodeType = "mapped";
          priority = "-1";
          maxLogSizeMB = "10";
          pollInterval = "2000";
        }
        // lib.optionalAttrs (node.gpu == "nvidia") {
          NVIDIA_DRIVER_CAPABILITIES = "all";
          # All cards are mounted (see header); this is what keeps the node on
          # its own. NVENC opens through CUDA, so it honours the mask, and the
          # pinned card becomes CUDA index 0, so Tdarr's gpuSelect stays "-".
          CUDA_VISIBLE_DEVICES = nvidiaUuid node;
        };
        extraOptions =
          lib.optionals (node.gpu == "vaapi") [
            "--device=/dev/dri:/dev/dri"
            "--group-add=${toString config.ids.gids.render}"
            "--group-add=${toString config.ids.gids.video}"
          ]
          ++ lib.optionals (node.gpu == "nvidia") [ "--device=nvidia.com/gpu=all" ];
        volumes = [
          "/opt/tdarr/media:/mnt"
          "/opt/tdarr/tdarr-cache:/temp"
          "${node.stateDir}/configs:/app/configs"
          "${node.stateDir}/logs:/app/logs"
        ];
      }
    ) cfg.nodes;

    fileSystems = lib.mkMerge [
      (newMount "media" "/opt/tdarr/media" cfg.serverIP "1000" "1000")
      (newMount "tdarr-cache" "/opt/tdarr/tdarr-cache" cfg.serverIP "1000" "1000")
    ];
    environment.systemPackages = [ pkgs.cifs-utils ];
  };
}
