# Noctalia desktop shell: bar, launcher, notifications, wallpaper, control
# center (sound, Bluetooth, network). Started from hyprland.lua.
#
# Changes made in Noctalia's Settings window are saved to
# ~/.local/state/noctalia/settings.toml and win over the values below.
{
  inputs,
  lib,
  pkgs,
  ...
}:

let
  # Desktop Launcher only looks for apps in /usr/share and the home folder, so
  # it finds nothing on NixOS. Add the NixOS folders; every other plugin is
  # linked unchanged. The build fails if an update changes the patched line.
  communityPlugins = pkgs.runCommand "noctalia-community-plugins" { } ''
    mkdir $out
    ln -s ${inputs.noctalia-community-plugins}/* $out/
    rm $out/desktop-launcher
    cp -r --no-preserve=mode ${inputs.noctalia-community-plugins}/desktop-launcher $out/
    substituteInPlace $out/desktop-launcher/widget.luau --replace-fail \
      '"/usr/share/applications/",' \
      '"/usr/share/applications/", "/etc/profiles/per-user/projectcbl/share/applications/", "/run/current-system/sw/share/applications/",'
  '';
in

{
  # Noctalia's Bluetooth panel replaces Blueman. bt-agent (from Nixarchy)
  # accepts every pairing request by itself, so Noctalia could never ask.
  services.blueman.enable = false;
  systemd.user.services.bt-agent.enable = lib.mkForce false;

  home-manager.users.projectcbl = {
    imports = [ inputs.noctalia.homeModules.default ];

    programs.noctalia = {
      enable = true;
      # The patch curves the bar's segments up into the screen edge, lets the
      # clock segment be this wide, and keeps panels attached to the invisible
      # bar solid. Noctalia compiles locally because of it.
      package = inputs.nixpkgs-noctalia.legacyPackages.${pkgs.stdenv.hostPlatform.system}.noctalia.overrideAttrs (
        old: { patches = (old.patches or [ ]) ++ [ ./patches/noctalia-segments.patch ]; }
      );

      # Commands the plugins call.
      extraPackages = with pkgs; [
        curl
        ffmpeg
        grim
        hyprpicker
        imagemagick
        jq
        lua5_5 # Must match the Lua version Hyprland is built with.
        pulseaudio
        python3
        qrencode
        slurp
        tesseract
        translate-shell
        util-linux
        zbar
      ];

      settings = {
        shell.setup_wizard_enabled = false;

        # qylock stays the lock screen (SUPER+L, hypridle). With both enabled,
        # each would lock the session.
        lockscreen.enabled = false;

        wallpaper = {
          enabled = true;
          directory = "/home/projectcbl/Pictures/Wallpapers";
          default.path = "/home/projectcbl/Pictures/Wallpapers/Custom/wp14215581-google-art-wallpapers.png";
        };

        # Every Control Center tab, including the calendar the clock opens.
        # 600 to 1200; default 700.
        control_center.width = 1000;

        # Three separate segments: the bar itself is invisible, and the left and
        # right groups and the clock each draw their own background.
        bar.main = {
          position = "top";
          background_opacity = 0.0;
          compositor_blur = false; # Would blur the gaps between the segments.
          shadow = false;
          margin_edge = 0; # The curves need the bar to touch the screen edge.
          # 8 + the 12 px curve lines the segments up with the windows
          # (gaps_out = 20 in hyprland.lua).
          margin_ends = 8;
          padding = 0;
          capsule_thickness = 1.0;
          start = [ "group:left" ];
          center = [ "clock" ];
          end = [ "group:right" ];
          capsule_group = [
            {
              id = "left";
              members = [
                "launcher"
                "workspaces"
                "overview"
                "cat"
              ];
              fill = "surface";
              padding = 12;
              radius = 12;
            }
            {
              # Screen Toolkit, clipboard, keybinds and Hyprland Settings are
              # not here to save room; hyprland.lua has their shortcuts.
              id = "right";
              members = [
                "media"
                "discord-voice"
                "nixos-updates"
                "tray"
                "notifications"
                "network"
                "bluetooth"
                "input-volume"
                "volume"
                "control-center" # Its Home tab has the power button.
              ];
              fill = "surface";
              padding = 12;
              radius = 12;
            }
          ];
        };

        # Panels attach to the clock segment by default. The wallpaper picker is
        # wider than that segment, so it floats below it instead.
        shell.panel.wallpaper_placement = "floating";

        widget = {
          clock = {
            capsule = true;
            capsule_fill = "surface";
            # Makes the segment 890 px wide: 20 px past each side of the calendar
            # it opens, which is 85% of control_center.width.
            capsule_padding = 427;
            capsule_radius = 12;
          };
          # peek: icon only, with the text shown on hover.
          media = {
            peek = true;
            hide_when_no_media = true;
          };
          tray.drawer = true;
          network.show_label = false;
          bluetooth = {
            show_label = true;
            peek = true;
          };
          volume = {
            device = "output";
            peek = true;
          };
          input-volume = {
            type = "volume";
            device = "input";
            show_label = false;
            hide_when_inactive = true;
          };

          cat.type = "dotnetrob/cat:cat"; # Runs faster as CPU use rises.
          overview.type = "omerfuyar/overview:widget";
          discord-voice = {
            type = "raycursive/discord-voice:bar";
            show_channel_name = false;
            hide_when_disconnected = true;
          };
          nixos-updates.type = "dmopp/nixos-updates:updates";
        };

        # Bottom center of the wallpaper; windows cover it.
        desktop_widgets = {
          enabled = true;
          widget.launcher = {
            type = "yocraft/desktop-launcher:widget";
            output = "DP-1";
            cx = 1280.0;
            cy = 1350.0;
            settings.apps = [
              "firefox"
              "discord"
              "steam"
              "com.mitchellh.ghostty"
              "org.gnome.Nautilus"
            ];
          };
        };

        plugins = {
          # Community plugins come from flake.lock and never update themselves.
          auto_update = "official";
          enabled = [
            "alexander/screen-toolkit"
            "dmopp/nixos-updates"
            "dotnetrob/cat"
            "kenn/keybind-cheatsheet"
            "michael-retunzew/hyprland-settings"
            "omerfuyar/overview"
            "raycursive/discord-voice"
            "yocraft/desktop-launcher"
          ];
          source = [
            {
              name = "official";
              kind = "git";
              location = "https://github.com/noctalia-dev/official-plugins";
              enabled = true;
            }
            {
              name = "community";
              kind = "path";
              location = "${communityPlugins}";
              enabled = true;
            }
          ];
        };

        plugin_settings = {
          "raycursive/discord-voice".discord_binary = "/run/current-system/sw/bin/discord";
          "dmopp/nixos-updates" = {
            flake_dir = "/home/projectcbl/dotfiles";
            nixos_configuration = "projectcbl";
            check_interval_hours = 24;
          };
        };
      };
    };
  };
}
