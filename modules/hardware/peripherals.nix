{ pkgs, ... }:
let
  # BlueZ 5.87 discards every cached remote SEP, leaving the A2DP transport
  # stuck and audio silent until reconnect (bluez/bluez#2321). Fixed upstream
  # in b7d71e5 and released in 5.88; drop this once nixpkgs ships 5.88.
  bluez = pkgs.bluez.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      (pkgs.fetchpatch2 {
        name = "a2dp-fix-loading-remote-sep-from-cache";
        url = "https://git.kernel.org/pub/scm/bluetooth/bluez.git/patch/?id=b7d71e5067856b0daf2f1f73b3fc95483236610e";
        hash = "sha256-0+YmgVASf+aExTZ/AAvJOEUXNx03ks6n9qRiHX3CCXE=";
      })
    ];
  });
in
{
  hardware.bluetooth = {
    enable = true;
    package = bluez;
  };
  hardware.keyboard.qmk.enable = true;
  services.udev.packages = with pkgs; [ via ];
}
