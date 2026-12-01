# containers/

Container definitions migrated from the standalone
[`GeeM-Enterprises/dot-spacedock`](https://github.com/GeeM-Enterprises/dot-spacedock)
flake as part of the spacedock onboarding (dotfiles#14).

Two mechanisms are preserved — a container can run **as a service** or **adhoc** —
split hybrid-style: the generic *engine* lives in **gigpkgs**
(`gigpkgs.nixosModules.containers` → the `gigpkgs.containers.*` options), and the
spacedock-specific *payloads* live here as data. Payloads are opt-in: only the
ones imported by `services/default.nix` run.

## As a service — `containers/services/`

systemd-managed OCI containers via `virtualisation.oci-containers`.

- `services/default.nix` — aggregator; lists which payloads are enabled.
- `services/pihole.nix` (+ `pihole-config.nix`) — Pi-hole (enabled; needs the `pihole/*`
  sops keys) + nebula-sync, as slave to the memory-alpha master.
- `services/tdarr-node.nix` — Tdarr transcode node module (`gig.tdarrNode`); enabled on spacedock and ganoslal, see file header.
- `services/games-site.nix` — shared `games-site` nginx vhost (games.gignsky.com, :1801):
  the hub page at `/` and the shared `/status.js` each sub-page polls. `minecraft-create.nix`
  and `space-engineers.nix` each add their own sub-page to the same vhost (plus their own
  `status.json`, refreshed on a timer via a real status-protocol query) rather than running
  their own vhost.
- `services/minecraft-create.nix` — Create (NeoForge) Minecraft server; its page lives at
  `/minecraft/` on `games-site`.
- `services/space-engineers.nix` — Space Engineers dedicated server (Windows build under
  Wine, `devidian/spaceengineers` image). State in `/var/lib/space-engineers`, UDP
  27016 (game) + 8766 (Steam). Password-gated via the `space-engineers/password` sops
  key; its page lives at `/space-engineers/` on `games-site`.

### Versioning

Every service payload pins its image to the version the upstream flake built,
never `latest`: the flake tags `dockerTools.buildLayeredImage` with the version
from the project manifest, and the payload uses
`image = "${imageFile.imageName}:${imageFile.imageTag}"`. See "Container
Versioning" in the repo `CLAUDE.md` for the full checklist.

Enable one by uncommenting its import in `services/default.nix`. The host must
import `containers/services` (spacedock does) and have the engine on:

```nix
gigpkgs.containers = {
  enable = true;
  backend = "podman";   # or "docker"
  adhoc.enable = true;
};
```

You can also declare a service inline through the engine instead of a payload file:

```nix
gigpkgs.containers.services.myapp = {
  image = "docker.io/library/nginx:latest";
  ports = [ "8080:80" ];
};
```

⚠️ Some ported payloads carry hardcoded LAN IPs (`192.168.51.x`). Confirm them,
and keep secrets in sops-nix, before enabling.

## Adhoc — `containers/buzz/`, `containers/mini/`

`nixos-generators`-built OCI images plus podman/docker runner scripts, for
building and running containers by hand (`nix run .#buzz`, etc.).

- `buzz/` — "spacedock replication" image (Docker + Podman runner variants).
- `mini/` — minimal NixOS base image for `dockerTools.buildLayeredImage`.

These are **not wired into flake outputs**. To expose them, add a
`nixos-generators` input to `flake.nix` (`inputs.nixpkgs.follows = "nixpkgs"`)
and surface the module's `packages` / `nixosConfigurations`, e.g.:

```nix
# in flake.nix let-bindings
buzz = import ./containers/buzz { inherit inputs lib system; };
# then, in outputs:
packages.${system} = customPkgs // buzz.packages;
nixosConfigurations.buzz = buzz.nixosConfiguration;
```
