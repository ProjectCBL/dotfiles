# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, lib, pkgs, ... }:

let
  easyEffectsInputPreset = {
    input = {
      blocklist = [ ];
      plugins_order = [ "rnnoise#0" ];

      "rnnoise#0" = {
        bypass = false;
        enable-vad = true;
        input-gain = 0.0;
        model-path = "";
        output-gain = 0.0;
        release = 20.0;
        vad-thres = 95.0;
      };
    };
  };

  easyEffectsPresetFile =
    pkgs.writeText "easyeffects-rnnoise-input-preset.json"
      (builtins.toJSON easyEffectsInputPreset);
in
{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
    ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "projectcbl"; # Define your hostname.

  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [
    "steam"
    "discord"
    "steam-run"
    "nvidia-x11"
    "steam-original"
    "steam-unwrapped"
    "nvidia-settings"
    "nvidia-kernel-modules"
  ];

  # Configure network connections interactively with nmcli or nmtui.
  networking.networkmanager.enable = true;

  fileSystems."/mnt/ssd-1tb" = {
    device = "/dev/disk/by-uuid/F08CE6128CE5D2E0";
    fsType = "ntfs3";
    options = [
      "nofail"
      "uid=1000"
      "gid=100"
      "umask=0022"
    ];
  };

  systemd.tmpfiles.rules = [
    "L+ /home/projectcbl/SteamLibrary-1TB - - - - /mnt/ssd-1tb/SteamLibrary"
  ];

  # Enable Bluetooth support.
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  services.blueman.enable = true;
  services.upower.enable = true;

  # Set your time zone.
  time.timeZone = "America/New_York";

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Select internationalisation properties.
  # i18n.defaultLocale = "en_US.UTF-8";
  # console = {
  #   font = "Lat2-Terminus16";
  #   keyMap = "us";
  #   useXkbConfig = true; # use xkb.options in tty.
  # };

  # Enable the X11 windowing system.
  # services.xserver.enable = true;
  services.xserver = {
    enable = true;
    videoDrivers = [ "nvidia" ];
    windowManager.qtile.enable = true;
  };

  services.displayManager.defaultSession = "hyprland";

  hardware.nvidia = {
    open = false;
    modesetting.enable = true;
    nvidiaSettings = true;
    powerManagement.enable = true;
  };

  programs.hyprland.enable = true;
  programs.zsh.enable = true;

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    LIBVA_DRIVER_NAME = "nvidia";
    GBM_BACKEND = "nvidia-drm";
    __GLX_VENDOR_LIBRARY_NAME = "nvidia";
  };

  xdg.portal = {
    enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-gtk
      xdg-desktop-portal-hyprland
    ];
  };

  # Configure keymap in X11
  # services.xserver.xkb.layout = "us";
  # services.xserver.xkb.options = "eurosign:e,caps:escape";

  # Enable CUPS to print documents.
  # services.printing.enable = true;

  # Enable sound.
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;
  };

  security.rtkit.enable = true;

  system.activationScripts.easyeffectsPresets.text = ''
    install -d -m 0755 -o projectcbl -g users /home/projectcbl/.config/easyeffects
    install -d -m 0755 -o projectcbl -g users /home/projectcbl/.config/easyeffects/input
    install -d -m 0755 -o projectcbl -g users /home/projectcbl/.config/easyeffects/db
    chown projectcbl:users /home/projectcbl/.config/easyeffects
    install -m 0644 -o projectcbl -g users ${easyEffectsPresetFile} /home/projectcbl/.config/easyeffects/input/voice-cancellation.json
    install -m 0644 -o projectcbl -g users ${easyEffectsPresetFile} /home/projectcbl/.config/easyeffects/input/discord-voice.json
  '';

  systemd.user.services.easyeffects = {
    description = "EasyEffects audio processing";
    after = [
      "graphical-session.target"
      "pipewire.service"
      "pipewire-pulse.service"
      "wireplumber.service"
    ];
    wants = [
      "graphical-session.target"
      "pipewire.service"
      "pipewire-pulse.service"
      "wireplumber.service"
    ];
    wantedBy = [ "graphical-session.target" ];

    serviceConfig = {
      ExecStart = "${pkgs.easyeffects}/bin/easyeffects --gapplication-service";
      ExecStartPost = "${pkgs.writeShellScript "easyeffects-load-preset" ''
        sleep 2
        exec ${pkgs.easyeffects}/bin/easyeffects --load-preset voice-cancellation
      ''}";
      Restart = "on-failure";
    };
  };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.projectcbl = {
    isNormalUser = true;
    shell = pkgs.zsh;
    extraGroups = [ "wheel" ]; # Enable ‘sudo’ for the user.
    packages = with pkgs; [
      tree
    ];
  };

  programs.firefox.enable = true;
  programs.steam = {
    enable = true;
    extraCompatPackages = [ pkgs.dwproton-bin ];
  };

  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
  environment.systemPackages = with pkgs; [
    gh
    git
    zsh
    vim     
    wofi
    btop
    wget
    tmux
    grim
    unzip
    codex
    slurp
    waybar
    neovim
    easyeffects
    ghostty
    discord
    hyprlock
    hypridle
    nwg-look
    fastfetch
    hyprpaper
    xdg-utils
    playerctl
    quickshell
    pulsemixer
    pulseaudio
    wireplumber
    wl-clipboard
    bibata-cursors
    papirus-icon-theme
    kdePackages.dolphin
    kdePackages.gwenview
    swaynotificationcenter
  ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "26.05"; # Did you read the comment?

}
