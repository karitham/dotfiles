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
      packages = with pkgs; [
        ioskeley-mono.term-nf
        lexend
        nerd-fonts.jetbrains-mono
        nerd-fonts.lilex
        nerd-fonts.monaspace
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
