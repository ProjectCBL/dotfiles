{
  description = "projectcbl NixOS configuration with Omarchy via Nixarchy";

  nixConfig = {
    extra-substituters = [
      "https://nixarchy.cachix.org"
      "https://hyprland.cachix.org"
    ];
    extra-trusted-public-keys = [
      "nixarchy.cachix.org-1:05JOuIlsQOWY2/5DQMq7JEA1hwlhgvmMWowMfka8mMM="
      "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIITemDosxrE9/Kb+PfYvE="
    ];
  };

  inputs = {
    # Pinned to the September 2026 revisions of generation 47: generation 50,
    # built from newer ones, is broken. To move forward again, restore
    # nixos-26.05, nixos-unstable and (below) home-manager's release-26.05.
    nixpkgs.url = "github:NixOS/nixpkgs/21a67dc470149f337cecafbe965d8d252a390518";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/eaad089433ca2bb662274377d33df3d0e51ef28b";
    # Discord only, so it can be updated without moving anything else:
    #   nix flake update nixpkgs-discord
    nixpkgs-discord.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Likewise for dwproton only:
    #   nix flake update nixpkgs-dwproton
    nixpkgs-dwproton.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Likewise for Godot only:
    #   nix flake update nixpkgs-godot
    nixpkgs-godot.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Likewise for the Noctalia package only:
    #   nix flake update nixpkgs-noctalia
    nixpkgs-noctalia.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Home Manager module only; keep the tag in step with the package above.
    noctalia = {
      url = "github:noctalia-dev/noctalia/v5.8.0";
      inputs.nixpkgs.follows = "nixpkgs-noctalia";
    };
    # Third-party code that runs in the session, so it is pinned here instead of
    # being auto-updated by Noctalia:
    #   nix flake update noctalia-community-plugins
    noctalia-community-plugins = {
      url = "github:noctalia-dev/community-plugins";
      flake = false;
    };

    qylock = {
      url = "github:Darkkal44/qylock";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    nixarchy = {
      # Exact post-4.0.2 revision with explicit NixOS 26.05 support.
      url = "github:olafkfreund/nixarchy/0187b7059a807b2d37cbbacde970e29fc8d21447";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.url = "github:nix-community/home-manager/b1d1b60084970f9d1e2b72662639dab6d039be71";
    };
  };

  outputs =
    { nixpkgs, nixarchy, ... }@inputs:
    {
      nixosConfigurations.projectcbl = nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = [
          { nixpkgs.hostPlatform = "x86_64-linux"; }
          {
            # NixOS 26.05 does not yet package the picker Omarchy's portal
            # invokes. Import only that leaf package from unstable.
            nixpkgs.overlays = [
              (_final: _prev: {
                inherit (inputs.nixpkgs-unstable.legacyPackages.x86_64-linux)
                  hyprland-preview-share-picker
                  ;
              })
            ];
          }
          nixarchy.nixosModules.nixarchy
          inputs.qylock.nixosModules.default
          nixarchy.inputs.home-manager.nixosModules.home-manager
          ./nixos/system/configuration.nix
          ./nixos/nixarchy.nix
          ./nixos/noctalia.nix
          ./nixarchy-apps.nix
        ];
      };
    };
}
