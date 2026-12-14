{ lib, pkgs, ... }: {
  dev.albedo.enable = true;
  home.packages = [ pkgs.anomaly-hex ];

  # niri's GNOME shortcuts portal can't bind Hex's shortcuts, so fire the same
  # commands from the compositor; toggle fits niri's press-only binds.
  programs.niri.settings.binds = {
    "Super+R" = {
      action.spawn = [ (lib.getExe pkgs.anomaly-hex) "dictation" "toggle" ];
      repeat = false;
    };
    "Super+Shift+R" = {
      action.spawn = [ (lib.getExe pkgs.anomaly-hex) "annotate" "toggle" ];
      repeat = false;
    };
  };

  # Hex owns settings.json, so apply only the recording shortcuts here. Hex
  # running picks them up at once; stopped, they go into settings.json.
  home.activation.hexRecordingShortcuts = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    ${lib.getExe pkgs.anomaly-hex} settings apply ${./hex-recording-shortcuts.json} \
      || warnEcho "Could not apply Hex's recording shortcuts."
  '';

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
