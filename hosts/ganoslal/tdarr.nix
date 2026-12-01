# Tdarr on ganoslal: one node per NVIDIA card, off at boot.
#
#   just tdarr-on      start both nodes
#   just tdarr-off     stop both
#   just tdarr-pause   freeze both now (e.g. a heavy Discord stream); resume
#   just tdarr-resume  thaws them after pauseControl.resumeAfter
#   just tdarr-status
#
# Why two nodes: they yield differently.
#   ganoslal-970     GTX 970. Only carries a mirrored monitor for niri, so it
#                    keeps transcoding while you game. Maxwell NVENC: H.264 and
#                    8-bit HEVC encode; no HEVC decode on GM204 (ffmpeg falls
#                    back to the CPU for that side).
#   ganoslal-3060ti  RTX 3060 Ti, the card niri, Discord and games render on.
#                    Paused while a Steam game (or gamescope) runs, resumed a
#                    minute after it exits.
#
# Headroom for Discord: Discord has CUDA hidden (home/gig/ganoslal.nix), so it
# encodes on the CPU, which Nice 19 + idle IO already hand back on demand. On
# the GPU side it only needs a little render/decode time on the 3060 Ti; cap
# that node's GPU workers in the Tdarr UI (Nodes → ganoslal-3060ti) at 1–2 and
# leave CPU workers on the 970 node.
#
# Caveat: ganoslal's freezes with the Discord camera were an nvidia_uvm oops
# under CUDA/NVENC on the pinned legacy_580 driver. ffmpeg's NVENC path also
# goes through CUDA, so watch `journalctl -kf` the first few runs; if it
# reproduces, set both nodes to gpu = "none".
_: {
  gig.tdarrNode = {
    enable = true;
    autoStart = false;
    nodes = {
      ganoslal-970 = {
        gpu = "nvidia";
        nvidiaDevice = "nvidia.com/gpu=GPU-63599f76-2a7c-f0fa-c940-12cebf0938a7";
      };
      ganoslal-3060ti = {
        gpu = "nvidia";
        nvidiaDevice = "nvidia.com/gpu=GPU-dd9b90fa-4d4d-afe4-71f7-38f4745ef0ec";
        yieldToGames = true;
      };
    };
    pauseControl.enable = true;
  };

  # Name CDI devices by UUID, so the nodes above stay on the right card no
  # matter how the driver orders them.
  hardware.nvidia-container-toolkit.device-name-strategy = "uuid";
}
