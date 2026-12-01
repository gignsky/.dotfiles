# https://comfy.giglab.dev -> ComfyUI on ganoslal.
#
# The render box is ganoslal (the 3060 Ti); spacedock only carries the
# hostname on its existing cloudflared tunnel to ganoslal's password-checking
# nginx on the LAN (hosts/ganoslal/comfyui-web.nix). The CNAME is upserted by
# giglab-dns (hosts/spacedock/cloudflare-dns.nix) on the next switch.
#
# When ganoslal is off or asleep, Cloudflare shows a 502; nothing here fails.
_:
let
  comfy = import ../../vars/comfyui.nix;
in
{
  services.cloudflared.tunnels."1a878786-561d-427c-90cd-358f1b82aea4".ingress.${comfy.publicHost} = {
    service = "http://${comfy.lanAddress}:${toString comfy.lanPort}";
  };
}
