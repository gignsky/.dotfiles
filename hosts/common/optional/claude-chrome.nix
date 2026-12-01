# Google Chrome for Claude Code's browser integration (`claude --chrome`),
# with Bitwarden (pointed at vault.gignsky.com) and Claude in Chrome
# preinstalled.
#
# This is all system-level on purpose. Google Chrome on Linux only reads
# policies -- and so force-installed extensions and extension settings --
# from /etc/opt/chrome/policies/managed, which Home Manager can't write (its
# programs.google-chrome.extensions asserts on Linux for exactly this
# reason). programs.chromium writes those files for Chrome as well as
# Chromium/Brave. Claude Code writes its own native messaging host into
# ~/.config/google-chrome the first time it connects, so nothing is needed
# for that here.
{ pkgs, ... }:
let
  bitwardenId = "nngceckbapebfimnlniiiahkandclblb";
  claudeId = "fcoeoabgfenejglbffodgkkbkcdhcgfn"; # Claude in Chrome
in
{
  environment.systemPackages = [ pkgs.google-chrome ];

  programs.chromium = {
    enable = true;

    # ExtensionInstallForcelist: installed from the Web Store on first launch,
    # kept up to date, and can't be removed from inside the browser.
    extensions = [
      bitwardenId
      claudeId
    ];

    extraOpts = {
      # Bitwarden's managed storage (apps/browser/src/managed_schema.json in
      # bitwarden/clients): point the extension at the self-hosted vault so
      # the login screen already targets it. Only `base` needs setting.
      "3rdparty".extensions.${bitwardenId}.environment.base = "https://vault.gignsky.com";

      # Bitwarden is the password manager; stop Chrome offering to save too.
      PasswordManagerEnabled = false;
    };
  };
}
