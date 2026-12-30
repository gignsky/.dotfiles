# https://cache.giglab.dev -> the fleet binary cache (Harmonia) on this host.
#
# Carried on spacedock's existing cloudflared tunnel, which terminates TLS at
# Cloudflare and connects to Harmonia on loopback, so no port is opened to the
# internet. The proxied CNAME is upserted on the next switch by giglab-dns
# (hosts/spacedock/cloudflare-dns.nix). Clients add it as a second substituter
# (vars/binary-cache.nix `publicUrl`), which keeps off-LAN hosts like merlin
# using the cache.
#
# What this exposes: anyone can fetch any store path whose hash they know.
# Harmonia has no listing endpoint, and hashes of private inputs are not
# guessable, but treat everything built into spacedock's store as readable by
# whoever learns its hash (private-repo sources, closures). Nothing is
# writable: pushes go over SSH, not through this hostname.
{ config, ... }:
let
  vars = import ../../vars/binary-cache.nix;
  host = builtins.replaceStrings [ "https://" ] [ "" ] vars.publicUrl;
in
{
  services.cloudflared.tunnels."1a878786-561d-427c-90cd-358f1b82aea4".ingress.${host} = {
    service = "http://127.0.0.1:${toString config.binaryCache.server.port}";
  };
}
