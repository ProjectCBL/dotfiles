# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

let
  pkgsUnstable = import inputs.nixpkgs-unstable {
    config.allowUnfree = true;
    inherit (pkgs) system;
  };

  pkgsDiscord = import inputs.nixpkgs-discord {
    config.allowUnfreePredicate = pkg: lib.hasPrefix "discord" (lib.getName pkg);
    inherit (pkgs) system;
  };

  # nixpkgs still has 1.0.173, which never completes the voice encryption
  # handshake, so nobody can be heard. Drop this override (and the JSON file)
  # once nixpkgs-discord has 1.0.177 or newer.
  discord = pkgsDiscord.discord.override {
    source = lib.importJSON ./discord-source.json;
  };

  # nixpkgs still has 11.0-19; 11.0-20 adds kernel32 stubs that Wuthering
  # Waves 4.0 needs. Drop this override once nixpkgs-dwproton catches up.
  dwproton =
    inputs.nixpkgs-dwproton.legacyPackages.${pkgs.stdenv.hostPlatform.system}.dwproton-bin.overrideAttrs
      (
        finalAttrs: _: {
          version = "dwproton-11.0-20";
          toolName = "${finalAttrs.version}-x86_64";
          src = pkgs.fetchzip {
            url = "https://dawn.wine/dawn-winery/dwproton/releases/download/${finalAttrs.version}/${finalAttrs.version}-x86_64.tar.xz";
            hash = "sha256-1sQ7ryXJ+7YfltXP+0KNEINiMYvI58O9V2sQHm2JLwg=";
          };
        }
      );

  kyberVersion = "0.1.0-beta.6.4.13";
  kyberSource = pkgs.fetchurl {
    url = "https://github.com/simonlinuxcraft/kyber-linuxport-unofficial/releases/download/v${kyberVersion}/KyberLinuxPort-x86_64.AppImage";
    hash = "sha256-GRnHeGSLoqE1vXS5/ffMF/ZhJMznQ6w/OQ3/3WDo6b4=";
  };
  kyberAppDir = pkgs.appimageTools.extractType2 {
    pname = "kyber-launcher";
    version = kyberVersion;
    src = kyberSource;
  };
  kyberRuntime = pkgs.appimageTools.wrapAppImage {
    pname = "kyber-launcher";
    version = kyberVersion;
    src = kyberAppDir;
    extraPkgs = p: [
      p.gnutls
      p.nettle
      p.python3
    ];
  };
  kyberLauncher = pkgs.writeShellScriptBin "kyber-launcher" ''
    export KYBER_NO_AUTO_INSTALL=1
    export KYBER_UPDATE_URL=
    export __GL_MaxFramesAllowed=1
    exec ${kyberRuntime}/bin/kyber-launcher "$@"
  '';
  kyberQrcHandler = pkgs.buildFHSEnv {
    name = "kyber-qrc-handler";
    targetPkgs = p: [ p.zlib ];
    runScript = "${kyberAppDir}/usr/bin/cli/maxima-bootstrap";
  };
  kyberNxmHandler = pkgs.writeShellApplication {
    name = "kyber-nxm-handler";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      exec ${pkgs.bash}/bin/bash ${kyberAppDir}/usr/bin/cli/bin/nxm_handler.sh "$@"
    '';
  };
  kyberIcon = "${kyberAppDir}/usr/share/icons/hicolor/256x256/apps/kyber-linux.png";
  kyberDesktop = pkgs.makeDesktopItem {
    name = "kyber-linuxport";
    desktopName = "Kyber (Linux Port)";
    genericName = "Star Wars Battlefront II Mod Launcher";
    comment = "Unofficial Linux port of the Kyber mod launcher";
    exec = "${kyberLauncher}/bin/kyber-launcher %U";
    icon = kyberIcon;
    terminal = false;
    categories = [ "Game" ];
    startupWMClass = "kyber-linux";
    keywords = [
      "BF2"
      "Battlefront"
      "Kyber"
      "StarWars"
    ];
  };
  kyberQrcDesktop = pkgs.makeDesktopItem {
    name = "kyber-linuxport-qrc";
    desktopName = "Kyber QRC Handler";
    comment = "Receives qrc:// OAuth redirects for the Kyber EA login flow.";
    exec = "${kyberQrcHandler}/bin/kyber-qrc-handler %u";
    noDisplay = true;
    terminal = false;
    startupNotify = false;
    mimeTypes = [ "x-scheme-handler/qrc" ];
  };
  kyberNxmDesktop = pkgs.makeDesktopItem {
    name = "kyber-linuxport-nxm";
    desktopName = "Kyber NXM Handler";
    comment = "Receives nxm:// links for Kyber mod downloads.";
    exec = "${kyberNxmHandler}/bin/kyber-nxm-handler %u";
    noDisplay = true;
    terminal = false;
    startupNotify = false;
    mimeTypes = [ "x-scheme-handler/nxm" ];
  };

  # Qylock's shim omits hostName, so SDDM-oriented themes disable their
  # login and power handlers when used as a Quickshell session lock.
  qylockQuickshell = (
    inputs.qylock.legacyPackages.${pkgs.stdenv.hostPlatform.system}.mkQuickshell {
      defaultTheme = "pixel-dusk-city";
    }
  ).overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      shim="$out/share/qylock/shim/SddmShim.qml"
      substituteInPlace "$shim" \
        --replace-fail 'property var sddm: QtObject {' 'property var sddm: QtObject {
            property string hostName: "qylock"
        '
      substituteInPlace "$shim" \
        --replace-fail 'function reboot() {' 'function suspend() { Quickshell.execDetached(["systemctl", "suspend"]); }
            function reboot() {'
      # SDDM provides `keyboard`; Quickshell does not.
      substituteInPlace "$out/share/qylock/themes/pixel-dusk-city/Main.qml" \
        --replace-fail 'keyboard.numLock = true' 'if (typeof keyboard !== "undefined") keyboard.numLock = true'
      wrapProgram "$out/bin/qylock-lock" \
        --suffix QT_PLUGIN_PATH : "${pkgsUnstable.qt6.qtmultimedia}/lib/qt-6/plugins"
    '';
  });

  yahrQuickshell = pkgs.writeShellScriptBin "yahr-quickshell" ''
    export QML_IMPORT_PATH=${pkgs.kdePackages.qt5compat}/lib/qt-6/qml
    export QML2_IMPORT_PATH=${pkgs.kdePackages.qt5compat}/lib/qt-6/qml
    exec ${pkgs.quickshell}/bin/qs -n -p "$HOME/.config/quickshell" "$@"
  '';

  easyEffectsInputPreset = {
    input = {
      blocklist = [ ];
      plugins_order = [ "rnnoise#0" ];

      "rnnoise#0" = {
        bypass = false;
        # The voice gate muted quiet words and word endings on calls.
        enable-vad = false;
        input-gain = 0.0;
        model-path = "";
        output-gain = 0.0;
        release = 20.0;
        vad-thres = 95.0;
      };
    };
  };

  easyEffectsPresetFile = pkgs.writeText "easyeffects-rnnoise-input-preset.json" (
    builtins.toJSON easyEffectsInputPreset
  );
in
{
  imports = [
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
  ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  # NVIDIA 595 currently fails to compile against the 7.2 kernel snapshot.
  boot.kernelPackages = pkgs.linuxPackages_6_18;

  networking.hostName = "projectcbl"; # Define your hostname.

  # Qylock supplies both the SDDM login theme and the session lock screen.
  programs.qylock = {
    enable = true;
    theme = "pixel-dusk-city";
    quickshell.enable = false; # Use the patched wrapper below.
  };
  # Nixarchy also sets an SDDM theme; use qylock's selected theme.
  services.displayManager.sddm.theme = lib.mkForce "pixel-dusk-city";

  nixpkgs.config.allowUnfreePredicate =
    pkg:
    builtins.elem (lib.getName pkg) [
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
    fsType = "ntfs-3g";
    options = [
      "nofail"
      "uid=1000"
      "gid=100"
      "umask=0022"
    ];
  };

  fileSystems."/mnt/ssd-1tb/SteamLibrary/steamapps/compatdata" = {
    device = "/home/projectcbl/.local/share/Steam/ssd-compatdata";
    fsType = "none";
    options = [ "bind" "nofail" ];
    depends = [ "/mnt/ssd-1tb" ];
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

  # Nixarchy supplies the Omarchy Wayland session and its SDDM greeter.
  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.nvidia = {
    # Newer than the pinned nixpkgs provides; hashes are from nixos-unstable.
    # Remove this once nixpkgs is unpinned.
    package = config.boot.kernelPackages.nvidiaPackages.mkDriver {
      version = "620.85.02";
      sha256_64bit = "sha256-fk2KHmkMo9S5vVZQ0ZRQuGTvlw600Kizp038uEOV5TQ=";
      sha256_aarch64 = "sha256-h30YwEDEoCJG7wpY3zQ9xgajWTrbn8NCvEnm/Tb4vfI=";
      openSha256 = "sha256-pMAfJikevW482raBJdRBfqMwP9tJemA2znTVJRumPCo=";
      settingsSha256 = "sha256-FNI2CPrH4Bwde4lHH4jiR8veuZLkz9mzJqnYfRRkMws=";
      persistencedSha256 = "sha256-VpnStvOPKS7teaUY3enObBuDSaS4F1p71ZyXBV8T8as=";
    };
    open = false;
    modesetting.enable = true;
    nvidiaSettings = true;
    powerManagement.enable = true;
  };

  programs.zsh.enable = true;

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    GBM_BACKEND = "nvidia-drm";
    __GLX_VENDOR_LIBRARY_NAME = "nvidia";
  };

  xdg.mime = {
    addedAssociations = {
      "x-scheme-handler/nxm" = "kyber-linuxport-nxm.desktop";
      "x-scheme-handler/qrc" = "kyber-linuxport-qrc.desktop";
    };
    defaultApplications = {
      "x-scheme-handler/nxm" = "kyber-linuxport-nxm.desktop";
      "x-scheme-handler/qrc" = "kyber-linuxport-qrc.desktop";
    };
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
    extraCompatPackages = [ dwproton ];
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
    slurp
    vtsls
    waybar
    neovim
    nodejs
    ghostty
    discord
    hyprlock
    qylockQuickshell
    hypridle
    kyberDesktop
    kyberLauncher
    kyberNxmDesktop
    kyberNxmHandler
    kyberQrcDesktop
    kyberQrcHandler
    lutris
    prettier
    nwg-look
    fastfetch
    hyprpaper
    xdg-utils
    playerctl
    typescript
    quickshell
    yahrQuickshell
    pulsemixer
    pulseaudio
    easyeffects
    wireplumber
    wl-clipboard
    bibata-cursors
    papirus-icon-theme
    pkgsUnstable.codex
    kdePackages.dolphin
    kdePackages.gwenview
    swaynotificationcenter
    kdePackages.qtdeclarative
    wineWow64Packages.stable
    winetricks
  ];

  # Kyber's self-installer and updater are disabled above. NixOS owns the
  # launcher, desktop entries, and protocol handlers instead.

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
