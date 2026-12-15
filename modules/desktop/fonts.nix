{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [ ./font-options.nix ];

  config = lib.mkIf config.desktop.enable {
    fonts = {
      # niri-flake sets this true with mkDefault; keep the default font set out.
      enableDefaultPackages = false;

      packages = with pkgs; [
        ioskeley-mono.term-nf
        lexend
        nerd-fonts.jetbrains-mono
        noto-fonts
        noto-fonts-cjk-sans
        noto-fonts-color-emoji
      ];

      fontconfig = {
        useEmbeddedBitmaps = true;
        defaultFonts = {
          monospace = config.fonts.mono;
          sansSerif = [
            "Lexend"
            "Noto Color Emoji"
          ];
          serif = [
            "Noto Serif"
            "Noto Color Emoji"
          ];
          emoji = [ "Noto Color Emoji" ];
        };
      };
    };
  };
}
