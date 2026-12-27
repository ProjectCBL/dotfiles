{
  inputs,
  pkgs,
  ...
}:

let
  # Upstream revision 0187b70 accidentally indents its only Python -c block.
  # This wrapper supplies the missing suite header without modifying Omarchy.
  python3ForOmarchy = pkgs.writeShellScriptBin "python3" ''
    if [ "$#" -ge 2 ] && [ "$1" = "-c" ]; then
      code="$2"
      shift 2
      exec ${pkgs.python3}/bin/python3 -c $'if True:\n'"$code" "$@"
    fi
    exec ${pkgs.python3}/bin/python3 "$@"
  '';
  omarchyPackage = (
    (pkgs.extend inputs.nixarchy.overlays.default).omarchy.override {
      python3 = python3ForOmarchy;
    }
  );

  # OBS projectors die on NVIDIA + Hyprland: the NVIDIA EGL driver enables
  # explicit sync (wp_linux_drm_syncobj) on the projector surface, then Qt
  # commits an SHM buffer without an acquire point, and Hyprland kills the
  # client ("Missing acquire timeline"). Disabling explicit sync for OBS only
  # avoids it. Drop this once Qt / NVIDIA fix the interaction.
  obsNoExplicitSync = pkgs.symlinkJoin {
    name = "obs-studio-${pkgs.obs-studio.version}";
    paths = [ pkgs.obs-studio ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/obs --set __NV_DISABLE_EXPLICIT_SYNC 1
    '';
  };
in

{
  programs.nixarchy = {
    enable = true;
    user = "projectcbl";
    flake = "/home/projectcbl/dotfiles";
    package = omarchyPackage;

    # Replaced by the wrapped OBS below.
    preinstallsExclude = [ "obs-studio" ];
  };

  environment.systemPackages = [ obsNoExplicitSync ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;

    users.projectcbl = {
      imports = [ inputs.nixarchy.homeManagerModules.nixarchy ];

      home = {
        username = "projectcbl";
        homeDirectory = "/home/projectcbl";
        stateVersion = "26.05";
      };

      programs.nixarchy = {
        enable = true;
        package = omarchyPackage;

        # Keep the existing LazyVim checkout completely under dotfile control.
        neovim = "off";
      };
    };
  };
}
