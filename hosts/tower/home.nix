{ config, pkgs, inputs, theme, system, lib, ... }:

{
  colorScheme = inputs.nix-colors.colorSchemes."${theme}";

  # Render on the GPU driving DisplayPort even when UEFI prefers the iGPU.
  programs.niri.settings.debug.render-drm-device = "/dev/dri/by-path/pci-0000:01:00.0-render";

  imports = [
    # base
    ../../home/common.nix
    ../../home/vscode.nix
    ../../home/looks.nix

    # gnome
    # ../../home/flameshot.nix

    # hyprland
    # ../../home/tiled.nix
    # ../../home/rofi.nix
    # ../../home/waybar.nix

    # niri
    ../../home/niri.nix
    ../../home/rofi.nix
    ../../home/waybar_niri.nix
    ../../home/swayidle.nix
    ../../home/swaylock.nix
    ../../home/swaync.nix
    ../../home/xwayland-satellite.nix

    inputs.nix-colors.homeManagerModules.default
  ];
}
