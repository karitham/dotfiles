{ lib, ... }: {
  imports = [ ./handy.nix ];

  desktop.noctalia.enable = true;

  dev.albedo.enable = true;
  services.albedo.web.enable = true;

  # dev.gallant.local = {
  #   enable = true;
  #   gpuLayers = 99;
  #   package = pkgs.callPackage ../../pkgs/llama-cpp-d1/package.nix { vulkanSupport = true; };
  # };

  programs.waybar.settings.mainBar.battery.bat = lib.mkForce "BAT0";
}
