{
  # Notification daemon for niri. Entirely new -- bspwm never had one.
  services.mako = {
    enable = true;
    settings = {
      default-timeout = 5000;
      border-size = 2;
      border-color = "#88C0D0";
      background-color = "#2E3440";
      text-color = "#D8DEE9";
      max-visible = 5;

      "urgency=critical" = {
        border-color = "#BF616A";
        default-timeout = 0;
      };

      # Do-not-disturb, toggled from the bar (quickshell/qml/Notifications.qml
      # runs `makoctl mode -t do-not-disturb`). Notifications still arrive
      # and queue -- the bar counts them -- but nothing is drawn.
      "mode=do-not-disturb" = {
        invisible = 1;
      };
    };
  };
}
