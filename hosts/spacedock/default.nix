# Spacedock system configuration.
#
# Repurposed from the standalone `dot-spacedock` flake into the main fleet.
# Spacedock is a legacy-BIOS box (GRUB on /dev/sda), so it does NOT use the
# fleet's EFI defaults — its bootloader and hardware block are carried over.
#
# nixpkgs base: the fleet `nixpkgs` input is already the gigos-2605 gigpkgs
# super-nixpkgs channel, so spacedock rides gigos with no extra wiring.
#
# See engineering/enhancement-protocols/SEP-spacedock-onboarding.md.
{
  lib,
  config,
  configLib,
  pkgs,
  ...
}:
{
  imports = [
    # Hardware — carried from dot-spacedock. REGENERATE on the box with
    # `nixos-generate-config` before the first switch.
    ./hardware-configuration.nix

    # Core: locale, sops, sshd, samba, nix settings, virtualisation, vm-test, ...
    (configLib.relativeToRoot "hosts/common/core")

    # Containers — run-as-a-service OCI payloads (pihole enabled in the
    # aggregator; see containers/README.md). The runtime comes from the
    # gigpkgs container engine configured below.
    (configLib.relativeToRoot "containers/services")

    # Keep the router first in resolv.conf so spacedock never depends on its
    # own Pi-hole for DNS (image pulls, nix, the runner) once DHCP hands out .2.
    (configLib.relativeToRoot "hosts/common/optional/dns.nix")

    # Users
    (configLib.relativeToRoot "hosts/common/users/gig")

    # Fleet binary cache server (Harmonia + builder + roll-flow watcher)
    (configLib.relativeToRoot "hosts/spacedock/binary-cache.nix")

    # Self-hosted Actions runner driving kottonmouth's rolling-preview.yml
    # (beta.kottonmouthband.com + kottonmouth-keeper-dev start/stop).
    (configLib.relativeToRoot "hosts/spacedock/github-runner.nix")

    # Always-on Instagram login + weekly token refresh for christinasceramics.com.
    (configLib.relativeToRoot "hosts/spacedock/christina-auth.nix")

    # Column & Coin signup server (api.countthecoin.us), behind the notify form.
    (configLib.relativeToRoot "hosts/spacedock/column-and-coin-signup.nix")

    # Ready Room — the ship's Computer (MCP door onto the annex). Enabled once
    # its two secrets are in nix-secrets; see the file.
    (configLib.relativeToRoot "hosts/spacedock/ready-room.nix")

    # living-world — the game: page on the LAN, MCP face through the tunnel.
    # Enabled once its secret is in nix-secrets; see the file.
    (configLib.relativeToRoot "hosts/spacedock/living-world.nix")

    # https://comfy.giglab.dev, carried to ComfyUI on ganoslal.
    (configLib.relativeToRoot "hosts/spacedock/comfyui-tunnel.nix")

    # DNS records for every cloudflared tunnel hostname (kottonmouthband.com,
    # christinasceramics.com, giglab.dev), one DNS-edit token for all of them.
    (configLib.relativeToRoot "hosts/spacedock/cloudflare-dns.nix")

    # Build mode: the two game servers stop by themselves while a big Nix
    # build you started runs, and come back after; see the file.
    (configLib.relativeToRoot "hosts/spacedock/build-mode.nix")

    # zram swap + swap/writeback sysctls, shared with ganoslal and merlin.
    # Spacedock has no disk swap at all (hardware-configuration.nix), so zram
    # is its only swap: compressed RAM a build can spill into instead of the
    # OOM killer taking a game server or the build down.
    (configLib.relativeToRoot "hosts/common/optional/memory-tuning.nix")
  ];

  # Soft memory ceiling for nix-daemon and every build it forks (they share its
  # cgroup). Past it the kernel reclaims from the builds, pushing their cold
  # pages into zram, instead of squeezing the game servers and everything else
  # on the box. A ceiling, not a kill: MemoryMax would fail a build that
  # legitimately needs more. ~11.5 GiB of spacedock's ~15.5, leaving room for
  # the system and its smaller services.
  #
  # Only the memory cap from hosts/common/optional/nix-build-throttle.nix, on
  # purpose: that module also lowers max-jobs/cores and the daemon's CPU and IO
  # weights, and spacedock keeps its full build parallelism.
  #
  # To lift it for one big build without a rebuild (reverts on reboot):
  #   sudo systemctl set-property --runtime nix-daemon.service MemoryHigh=infinity
  systemd.services.nix-daemon.serviceConfig.MemoryHigh = "75%";
  # gigpkgs container engine — the module is injected in flake.nix as
  # `inputs.nixpkgs.nixosModules.containers`. Provides the OCI runtime for
  # containers that run either as a service (via `gigpkgs.containers.services`
  # or the payloads under containers/services) or adhoc (podman CLI + the
  # nixos-generators images under containers/{buzz,mini}).
  gigpkgs.containers = {
    enable = true;
    backend = "podman";
    adhoc.enable = true;
  };

  # Discrete AMD Polaris GPU (RX 470/480/570/580/590, PCI 1002:67df) bound to
  # the in-tree `amdgpu` driver. Enable the VA-API userspace so the tdarr-node
  # container can hardware-transcode via radeonsi. `libva-utils` supplies
  # `vainfo` for on-box diagnosis. See containers/services/tdarr-node.nix.
  # Tdarr node (containers/services/tdarr-node.nix). Container name and state
  # dir pinned to their pre-module values so the node keeps its identity and
  # the worker limits the server has stored for it.
  gig.tdarrNode = {
    enable = true;
    nodes.spacedock = {
      containerName = "tdarr-node";
      stateDir = "/var/lib/tdarr";
      gpu = "vaapi";
    };
  };

  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      libva-vdpau-driver
      libva-utils
    ];
  };

  networking = {
    hostName = "spacedock";
    networkmanager.enable = true;
  };

  boot = {
    # Bootloader — legacy BIOS (GRUB on the primary disk). Carried from
    # dot-spacedock; adjust `device` if the disk differs after regeneration.
    loader.grub = {
      enable = true;
      device = "/dev/sda";
    };
    kernelPackages = lib.mkDefault pkgs.linuxPackages_6_12;
  };

  # broadcom-sta's package name embeds the running kernel version, so a
  # hardcoded entry breaks on every kernel bump. Derive the suffix from the
  # actual kernel version so this auto-tracks kernel updates. The driver
  # version prefix (6.30.223.271-59) is frozen upstream (unmaintained driver).
  # NOTE: build from kernel.version, NOT broadcom_sta.name — referencing the
  # insecure package's own name here would recurse through the permit check.
  nixpkgs.config.permittedInsecurePackages = [
    "broadcom-sta-6.30.223.271-59-${config.boot.kernelPackages.kernel.version}"
  ];

  # Tailscale defaults to enabled fleet-wide; keep it off here until configured.
  tailscale.enable = false;

  # stateVersion reflects spacedock's ORIGINAL install (dot-spacedock = 25.05).
  # Do NOT bump. https://nixos.wiki/wiki/FAQ/When_do_I_update_stateVersion
  system.stateVersion = "25.05";
}
