{
  lib,
  config,
  inputs',
  ...
}:
{
  config = lib.mkIf config.desktop.enable { home.packages = [ inputs'.helium.packages.default ]; };
}
