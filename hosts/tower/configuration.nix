{ config, pkgs, inputs, theme, system, ... }:

{
  imports = [
    ./hardware-configuration.nix
    inputs.home-manager.nixosModules.default
  ];

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.configurationLimit = 5;

  nix.gc = {
    automatic = true;
    dates = "weekly";
  };

  # Prune saved system generations before collecting their unused store paths.
  systemd.services.nix-gc.preStart = ''
    ${config.nix.package}/bin/nix-env --profile /nix/var/nix/profiles/system --delete-generations +5
  '';

  # Hostname
  networking.hostName = "nixos";

  # Networking
  networking.networkmanager = {
    enable = true;
    settings.connection = {
      "ethernet.mtu" = 1452;
      "wifi.mtu" = 1452;
    };
  };

  # This alternative ACPI driver signals PID 1 directly, bypassing logind.
  # It can load alongside the regular button driver on affected kernels.
  # https://github.com/NixOS/nixpkgs/issues/577729
  boot.blacklistedKernelModules = [ "tiny_power_button" ];

  services.logind.settings.Login = {
    HandlePowerKey = "ignore";
    HandlePowerKeyLongPress = "ignore";
  };

  # Apply logind configuration changes during nixos-rebuild switch without
  # restarting logind and disrupting the graphical session.
  systemd.services.systemd-logind.reloadTriggers = [
    config.environment.etc."systemd/logind.conf".source
  ];

  # Ignore both ACPI devices that expose the chassis power button. The
  # separate sleep button remains available, as does explicit suspend.
  # Match the parent device, since ID_PATH may use acpi- or platform-.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="input", KERNEL=="event*", KERNELS=="PNP0C0C:00", TAG-="power-switch", ENV{LIBINPUT_IGNORE_DEVICE}="1"
    ACTION=="add", SUBSYSTEM=="input", KERNEL=="event*", KERNELS=="LNXPWRBN:00", TAG-="power-switch", ENV{LIBINPUT_IGNORE_DEVICE}="1"
  '';

  # Time and locale settings
  time.timeZone = "Europe/Vienna";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "de_AT.UTF-8";
    LC_IDENTIFICATION = "de_AT.UTF-8";
    LC_MEASUREMENT = "de_AT.UTF-8";
    LC_MONETARY = "de_AT.UTF-8";
    LC_NAME = "de_AT.UTF-8";
    LC_NUMERIC = "de_AT.UTF-8";
    LC_PAPER = "de_AT.UTF-8";
    LC_TELEPHONE = "de_AT.UTF-8";
    LC_TIME = "de_AT.UTF-8";
  };

  # Printing
  services.printing.enable = true;

  # QMK
  hardware.keyboard.qmk.enable = true;

  # Keep a history of machine checks and corrected hardware errors.
  hardware.rasdaemon.enable = true;

  services.hardware.openrgb = {
    enable = true;
    motherboard = "intel";
  };

  # Pipewire for audio
  services.pulseaudio.enable = false;
  hardware.bluetooth.enable = true;
  # services.blueman.enable = true;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # User account
  users.users.gio = {
    isNormalUser = true;
    # shell = pkgs.zsh; # defined in modules/base.nix; redundant, but kept for reference
    extraGroups = [ "networkmanager" "wheel" "docker" "kvm" "keyd" ];
  };

  security.sudo.wheelNeedsPassword = false;

  home-manager = {
    extraSpecialArgs = {
      inherit inputs;
      inherit theme;
      inherit system;
      niriStable = inputs.niri-stable;
    };
    users = {
      "gio" = import ./home.nix;
    };
    sharedModules = [
      ./vars.nix
    ];
  };

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;
  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;

  # System version
  system.stateVersion = "25.05";
}
