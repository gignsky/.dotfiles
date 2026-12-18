# This is your home-manager configuration file
# Use this to configure your home environment (it replaces ~/.config/nixpkgs/home.nix)
{
  # inputs,
  pkgs,
  ...
}:
{
  # You can import other home-manager modules here
  imports = [
    # Or modules exported from other flakes (such as nix-colors):
    # inputs.nix-colors.homeManagerModules.default

    ./home.nix
    ./common/optional/niri.nix # Enable niri window manager configuration (Wayland; pulls in quickshell/mako/hyprlock)
    ./common/optional/thunderbird.nix # WorkMail account, declaratively configured
    ./common/optional/thunderbird-gmail.nix # Personal Gmail accounts, OAuth2
    ./common/optional/thunderbird-fastmail.nix # Column & Coin Fastmail account, OAuth2
    ./common/optional/minecraft-create.nix
    ./common/optional/station.nix # Ready Room station (GUI); needs the ready-room input past roll 50
    # ./common/optional/vscode
    # ./cams-countertop.nix
  ];

  # Merlin is a single-display laptop; the docked-monitor case was already
  # unused (commented out) in the bspwm-era resource file, so it's not
  # ported. niri's auto scale picked 1.5 (1706x1066 logical) on this
  # 2560x1600 panel, which made text too big -- pin it lower. Try 1.0 for
  # even smaller, 1.25 -> 1.33 -> 1.5 for larger.
  niriHostConfig = ''
    output "eDP-1" {
        scale 1.25
    }
  '';

  # Status bar (common/optional/quickshell): the full bar on the panel, with
  # the laptop modules -- battery (BAT1/AC1, the defaults), backlight, and
  # the power-saver/balanced/performance switcher, whose daemon is enabled
  # in hosts/merlin/default.nix.
  quickshellBar = {
    mainOutput = "eDP-1";
    laptop = true;
    # hibernate = true;  # NOT enabled: no boot.resumeDevice / resume= is
    # declared for merlin, so hibernate would not come back. The power menu
    # shows Hibernate greyed. Set this together with boot.resumeDevice (the
    # swap partition in hosts/merlin/hardware-configuration.nix, if it is
    # at least RAM-sized) in hosts/merlin/default.nix.
  };

  home.packages = with pkgs; [
    plex-desktop
    remmina
    ytmusic
    # bitwarden-cli
    # bitwarden-desktop
    discord
    audacity
    # makemkv
    steam
    # anydesk
    # bambu-studio
    claude-desktop
    obsidian
    gnumeric
  ];

  # https://nixos.wiki/wiki/FAQ/When_do_I_update_stateVersion
  home.stateVersion = "25.05";
}
