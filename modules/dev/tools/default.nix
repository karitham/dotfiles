{
  config,
  lib,
  pkgs,
  ...
}:
{
  config = lib.mkIf config.dev.enable {
    home.packages = [
      # The guided-review skill renders its pages with python3.
      pkgs.python3
      pkgs.sd
      pkgs.fd
      pkgs.uutils-coreutils-noprefix
      pkgs.libnotify
    ];

    programs = {
      zoxide.enable = true;
      carapace.enable = true;
      ripgrep.enable = true;
      bat.enable = true;
      less = {
        enable = true;
        config = ''
          #env
          LESS = -S -R -i
        '';
      };
    };
  };

  imports = [
    ./direnv.nix
    ./gallant.nix
    ./vale.nix
  ];
}
