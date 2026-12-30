# NixOS Dotfiles

This directory tracks the NixOS host configuration and Linux desktop user
configuration for `projectcbl`.

## Layout

```text
nixos/
  system/
    configuration.nix
    hardware-configuration.nix
  home/
    dot-config/
      ghostty/
      hypr/
      qtile/
      tmux/
      waybar/
      wofi/
```

The live system files in `/etc/nixos` and selected directories in
`~/.config` are symlinks back to these files.

The system is a flake because Nixarchy supplies Omarchy as NixOS and Home
Manager modules. After changing the configuration, apply it with:

```bash
sudo nixos-rebuild switch --flake ~/dotfiles#projectcbl
```

Log out after the first rebuild and select the **Omarchy** session. The old
Hyprland configuration remains available to the regular Hyprland session as a
fallback. After changing that fallback config, reload it with:

```bash
hyprctl reload
```

Nixarchy's Install menu records selections in `nixarchy-apps.nix`; applying
them remains declarative and rebuilds this flake.
