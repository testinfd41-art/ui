{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [
    ./apps/anki.nix
    ./apps/theme.nix
  ];
}
