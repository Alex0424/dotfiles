# Dotfiles

A centralized collection of configuration files for my Linux systems.

## Preview

### Hyprland

![Hyprland](./images/hyprland.png)

### Waybar

![Waybar](./images/waybar.png)

### Neovim

![Neovim](./images/nvim.png)

### Wofi

![Wofi](./images/wofi.png)

## Requirements

The following software versions (or newer) are required for full compatibility:

```conf
hyprland >= 0.51.1
kitty    >= 0.43.1
starship >= 1.21.1
nvim     >= 0.12.0 (Neovim)
code     >= 1.116.0 (Visual Studio Code)
waybar   >= 0.13.0
wofi     >= 1.5.3
rofi    >= 1.7.9
ranger   >= 1.9.4
hyprlock >= 0.9.2
neardfont >= 3.0.0
```

## Installation

```sh
./install.sh      # ask before each change
./install.sh -y   # yes to every change
./install.sh -n   # dry run: show what would change
```

It symlinks `.config/*` into `~/.config`, the home dotfiles (`.bashrc`, `.gitconfig*`) into `~` and, on NixOS, `configuration.nix` into `/etc/nixos`. Anything already in the way is moved to a `.bak-<timestamp>` backup, so it is safe to re-run.

Software is declared in `configuration.nix`. Apply it with `sudo nixos-rebuild switch`.

Machine-specific or work aliases go in `~/.bashrc.d/*.sh`: `.bashrc` sources them and git never sees them.
