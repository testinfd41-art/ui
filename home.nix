{
  config,
  inputs,
  pkgs,
  ...
}:
let
  dotfiles = "${config.home.homeDirectory}/nixos-dotfiles/config";
  localfiles = "${config.home.homeDirectory}/nixos-dotfiles/local";
  create_symlink = path: config.lib.file.mkOutOfStoreSymlink path;

  configs = {
    niri = "niri";
    nvim = "nvim";
    fastfetch = "fastfetch";
    foot = "foot";
    noctalia = "noctalia";
    emacs = "emacs";
    kitty = "kitty";
  };
in

{

  imports = [
    ./modules/home
  ];

  home.username = "chris";
  home.homeDirectory = "/home/chris";
  services.udiskie = {
    enable = true;
  };
  home.stateVersion = "26.05";
  programs.bash = {
    enable = true;
    shellAliases = {
      nrs = "sudo nixos-rebuild switch --flake ~/nixos-dotfiles#dope-nixos";
    };
    initExtra = ''
          export PATH="$HOME/.local/bin:$HOME/bin:$PATH"
      	  export PS1="\[\e[38;5;75m\]\u@\h \[\e[38;5;113m\]\w \[\e[38;5;189m\]\$ \[\e[0m\]"
    '';
  };

  programs.noctalia.enable = true;

  programs.emacs = {
    enable = true;
    package = pkgs.emacs-pgtk;

    extraPackages = epkgs: [
      epkgs.nix-mode
      epkgs.nixfmt
      epkgs.corfu
    ];
  };

  services.emacs = {
    enable = true;
    defaultEditor = true;
  };

  home.packages = with pkgs; [
    ripgrep
    nixd
    nixpkgs-fmt
    nixfmt
    jq
    nodejs
    gcc
    fzf
    fd
    git
  ];
  xdg.configFile = builtins.mapAttrs (name: subpath: {
    source = create_symlink "${dotfiles}/${subpath}";
    recursive = true;
  }) configs;

  home.file.".local/bin" = {
    source = create_symlink "${localfiles}/bin/";
    recursive = true;
  };
}
