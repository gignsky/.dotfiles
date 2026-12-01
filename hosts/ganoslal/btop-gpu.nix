# Let btop see both NVIDIA cards (GTX 970 + RTX 3060 Ti).
#
# btop is built with GPU support (-DBTOP_GPU=ON) but loads NVML at runtime
# with dlopen("libnvidia-ml.so"). nixpkgs only adds the driver runpath
# (/run/opengl-driver/lib) when cudaSupport is on, so the stock package logs
# "Failed to load libnvidia-ml.so, NVIDIA GPUs will not be detected" and the
# GPU boxes stay empty. cudaSupport here only pulls in autoAddDriverRunpath --
# no CUDA toolkit -- so this is a cheap rebuild of btop alone.
#
# The boxes themselves (gpu0/gpu1 under the CPU box) are turned on in
# home/gig/ganoslal.nix, since btop.conf is a mutable user file.
_: {
  nixpkgs.overlays = [
    (_final: prev: {
      btop = prev.btop.override { cudaSupport = true; };
    })
  ];
}
