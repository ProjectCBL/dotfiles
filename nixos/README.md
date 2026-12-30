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

## Noctalia

`nixos/noctalia.nix` sets up the Noctalia shell (bar, launcher, notifications,
wallpaper, sound and Bluetooth panels) and its plugins; `hyprland.lua` starts
it. Changes made in its Settings window go to
`~/.local/state/noctalia/settings.toml` and win over the Nix values.

Community plugins are pinned in `flake.lock`. To update them:

```bash
nix flake update noctalia-community-plugins
```

| Key | Opens |
| --- | --- |
| `SUPER+Space`, `SUPER+A` | Launcher |
| `SUPER+N` | Control center (sound, Bluetooth, network) |
| `SUPER+B` | Clipboard history |
| `SUPER+,` | Noctalia settings |
| `SUPER+Shift+,` | Hyprland settings |
| `SUPER+Tab` | Workspace overview |
| `SUPER+F1` | Keybind cheatsheet |
| `SUPER+T` | Screen tools |
| `ALT+Tab` | Window switcher |
