# Binary caches for Star Citizen (nix-citizen), split out of star-citizen.nix
# so a host can take them one rebuild ahead of the game itself.
#
# Why: gig is not a nix trusted-user, so a substituter only reaches the
# daemon after the switch that adds it. Rebuilding with star-citizen.nix
# straight away would miss the cache and compile wine-astral locally (hours).
# Stage 1: import this file alone and rebuild. Stage 2: import star-citizen.nix
# (which imports this too) and rebuild again -- wine-astral is then fetched.
#
# Same pattern as modules/nixos/binary-cache/client.nix. nix-gaming's cache
# is listed too since nix-citizen's wine/dxvk stack derives from it.
_: {
  nix.settings = {
    extra-substituters = [
      "https://nix-citizen.cachix.org"
      "https://nix-gaming.cachix.org"
    ];
    extra-trusted-public-keys = [
      "nix-citizen.cachix.org-1:lPMkWc2X8XD4/7YPEEwXKKBg+SVbYTVrAaLA2wQTKCo="
      "nix-gaming.cachix.org-1:nbjlureqMbRAxR1gJ/f3hxemL9svXaZF/Ees8vCUUs4="
    ];
  };
}
