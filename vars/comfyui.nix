# ComfyUI on the web: the shared values both ends need.
#
# ganoslal runs ComfyUI on loopback (hosts/common/optional/comfyui.nix) behind
# a password-checking nginx on `lanPort` (hosts/ganoslal/comfyui-web.nix).
# spacedock's cloudflared tunnel carries `publicHost` to that port
# (hosts/spacedock/comfyui-tunnel.nix); giglab-dns upserts its CNAME.
{
  publicHost = "comfy.giglab.dev";

  # ganoslal's LAN address. It comes from DHCP (NetworkManager, method auto),
  # so keep a reservation for it on the router; if it moves, change it here
  # and rebuild spacedock.
  lanAddress = "192.168.51.50";
  lanPort = 8189;
}
