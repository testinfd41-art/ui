{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    inputs.luciole.nixosModules.default
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "dope-nixos";
  networking.networkmanager.enable = true;

  time.timeZone = "Asia/Kolkata";

  nixpkgs.config.allowUnfree = true;
  services.displayManager.ly.enable = true;
  programs.niri.enable = true;
  programs.luciole.enable = true;

  zramSwap = {
    enable = true;
    priority = 100;
    algorithm = "lz4";
    memoryPercent = 75;
  };

  users.users.chris = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    packages = with pkgs; [
      tree
    ];
  };

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  hardware.bluetooth.enable = false;
  hardware.graphics.enable = true;
  services.gvfs.enable = true;
  services.udisks2.enable = true;
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;
  hardware.i2c.enable = true;
  hardware.i2c.group = "i2c";
  programs.nix-ld.enable = true;

  services.pipewire.wireplumber.extraConfig."disable-microphones" = {
    "monitor.alsa.rules" = [
      {
        matches = [
          {
            "node.name" = "alsa_input.pci-0000_03_00.6.HiFi__Mic1__source";
          }
        ];
        actions = {
          update-props = {
            "node.disabled" = true;
          };
        };
      }
      {
        matches = [
          {
            "node.name" = "alsa_input.pci-0000_03_00.6.HiFi__Mic2__source";
          }
        ];
        actions = {
          update-props = {
            "node.disabled" = true;
          };
        };
      }
    ];
  };

  xdg.portal = {
    enable = true;
    extraPortals = [
      inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default
      pkgs.xdg-desktop-portal-gtk
    ];
    config.niri = {
      default = [
        "gnome"
        "gtk"
      ];
      "org.freedesktop.impl.portal.FileChooser" = [
        "luciole"
        "gtk"
      ];
    };
  };

  security = {
    polkit.enable = true;
    rtkit.enable = true;
  };

  nix.settings = {
    extra-substituters = [
      "https://noctalia.cachix.org"
    ];

    extra-trusted-public-keys = [
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
    ];
  };

  environment.systemPackages = with pkgs; [
    neovim
    git
    foot
    btop
    htop
    yazi
    fastfetch
    pulseaudio
    pavucontrol
    libnotify
    libva-utils
    mpv
    brightnessctl
    papirus-icon-theme
    xwayland-satellite
    ffmpegthumbnailer
    ddcutil
    playerctl
    imagemagick
    nvd
    unzip
    wl-clipboard
    yt-dlp
    ffmpeg
    obs-studio
    pdfarranger
    zenity
    librewolf
    brave-origin
    kitty
    emacs-all-the-icons-fonts
    xdg-utils
    kdlfmt
    stylua
    python3
    qimgv
    kdePackages.okular
    telegram-desktop
    keepassxc
    foliate
  ];

  programs.localsend.enable = true;

  fileSystems = {
    "/".options = [ "compress=zstd" ];
    "/home".options = [ "compress=zstd" ];
    "/nix".options = [
      "compress=zstd"
      "noatime"
    ];
  };

  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [ "/" ];
  };

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    ubuntu-sans
    nerd-fonts.symbols-only
    cantarell-fonts
  ];

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  system.stateVersion = "26.05";
}
