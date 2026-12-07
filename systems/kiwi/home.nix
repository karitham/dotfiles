{ ... }: {
  dev.albedo.enable = true;

  dev.rex = {
    enable = true;
    tailnetName = "kiwi-rex";
  };

  # dev.gallant.local = {
  #   enable = true;
  #   gpuLayers = 99;
  #   package = pkgs.callPackage ../../pkgs/llama-cpp-d1/package.nix { vulkanSupport = true; };
  # };
}
