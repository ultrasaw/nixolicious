{
  description = "Nix configuration for my setup";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    opencode.url = "github:anomalyco/opencode/dev";
    hyprland.url = "github:hyprwm/Hyprland";
    nix-colors.url = "github:misterio77/nix-colors";
    # stylix.url = "github:danth/stylix";
    niri-stable.url = "github:YaLTeR/niri/v25.08";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hyprland-contrib = {
      url = "github:hyprwm/contrib";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hyprland-plugins = {
      url = "github:hyprwm/hyprland-plugins";
      inputs.hyprland.follows = "hyprland";
    };

    # Scrolling window manager
    niri = {
      url = "github:sodiboo/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    astal = {
      url = "github:aylur/astal";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, ... }@inputs: 
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      lib = nixpkgs.lib;
      theme = "sakura";
      unstablePkgs = import inputs.nixpkgs-unstable {
        inherit system;
        config.allowUnfree = true;
      };

      # define the overlay function
      unstable-overlay = final: prev: {
        unstable = unstablePkgs;
        opencode =
          let
            upstream = inputs.opencode.packages.${system}.opencode;
            hashes = builtins.fromJSON (builtins.readFile ./opencode-hashes.json);
            hash = hashes.${inputs.opencode.rev} or null;
            package = if hash == null then upstream else upstream.override {
              node_modules = upstream.node_modules.override { inherit hash; };
            };
          in
          package.overrideAttrs (old: {
            patches = (old.patches or []) ++ [ ./patches/opencode-background-completions.patch ];
          });
      };

    in {
      apps.${system}.update-opencode = {
        type = "app";
        program = lib.getExe (pkgs.writeShellApplication {
          name = "update-opencode";
          runtimeInputs = [ pkgs.coreutils pkgs.git pkgs.gnused pkgs.jq pkgs.util-linux ];
          text = builtins.readFile ./scripts/update-opencode.sh;
        });
      };

      nixosConfigurations.tower = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs theme system;
        };
        modules = [
          { nixpkgs.overlays = [ unstable-overlay ]; }
          # base
          ./hosts/tower/configuration.nix
          ./modules/base.nix
          ./modules/remote-access.nix
          ./modules/python.nix
          ./modules/go.nix
          ./modules/rust.nix
          ./modules/resend.nix
          ./modules/nvidia.nix
          ./modules/steam.nix
          ./modules/node.nix

          # niri
          ./modules/niri.nix
          ./modules/greetd_niri.nix
          inputs.niri.nixosModules.niri

          # gnome
          # ./modules/gnome.nix

          # hyprland
          # ./modules/greetd.nix
          # ./modules/hyprland.nix
          # ./modules/stylix.nix
          
          inputs.home-manager.nixosModules.default
          # inputs.stylix.nixosModules.stylix
        ];
      };
    };
}
