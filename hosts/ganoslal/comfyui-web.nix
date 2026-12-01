# The web door to ComfyUI: nginx on ganoslal, port 8189, with a password.
#
# ComfyUI itself has no login and stays on 127.0.0.1:8188. Everything else
# reaches it through here -- the LAN at http://192.168.51.50:8189, and the
# world at https://comfy.giglab.dev via spacedock's cloudflared tunnel
# (hosts/spacedock/comfyui-tunnel.nix). Both ask for the same HTTP basic-auth
# login, one per person.
#
# Logins live in nix-secrets as `comfyui/htpasswd`, one `user:{PLAIN}password`
# line each (nginx's plain-text scheme; the file is sops-encrypted at rest and
# readable only by nginx on the box). Read or change them with `just sops`;
# nginx restarts on its own when the secret changes.
#
# Anyone logged in can install custom nodes through ComfyUI Manager, which is
# code running as the `comfyui` user -- give logins only to people trusted
# with that.
#
# The port is opened to the home LAN (IPv4 192.168.51.0/24) only, so the
# box's global IPv6 addresses don't expose it.
{ config, ... }:
let
  comfy = import ../../vars/comfyui.nix;
  upstream = "http://127.0.0.1:${toString config.services.comfyui.port}";
  lan = "192.168.51.0/24";
in
{
  sops.secrets."comfyui/htpasswd" = {
    owner = "nginx";
    restartUnits = [ "nginx.service" ];
  };

  services.nginx = {
    enable = true;
    virtualHosts.comfyui = {
      default = true;
      listen = [
        {
          addr = "0.0.0.0";
          port = comfy.lanPort;
        }
        {
          addr = "[::]";
          port = comfy.lanPort;
        }
      ];
      basicAuthFile = config.sops.secrets."comfyui/htpasswd".path;

      locations."/" = {
        proxyPass = upstream;
        proxyWebsockets = true; # live progress and previews ride a websocket
        # Host/X-Forwarded-* headers. ComfyUI's Host-vs-Origin check only bites
        # when Host is a loopback name, and it tolerates the port `$host` drops.
        recommendedProxySettings = true;
        extraConfig = ''
          client_max_body_size 200m;   # image and workflow uploads
          proxy_buffering off;         # stream previews as they come
          proxy_read_timeout 1h;       # long renders, idle websocket
          proxy_send_timeout 1h;
        '';
      };
    };
  };

  networking.firewall = {
    extraCommands = ''
      iptables -A nixos-fw -p tcp -s ${lan} --dport ${toString comfy.lanPort} -j nixos-fw-accept
    '';
    extraStopCommands = ''
      iptables -D nixos-fw -p tcp -s ${lan} --dport ${toString comfy.lanPort} -j nixos-fw-accept || true
    '';
  };
}
