# Single definition of the monospace font stack, shared by the NixOS
# module (fonts.nix: packages + fontconfig alias) and the Home Manager
# module (home.nix: Ghostty font-family). Override once on the NixOS
# side with `fonts.mono = [ ... ]`; modules/desktop/default.nix bridges
# the value into the embedded HM user. Standalone HM configurations
# use the default below.
{ lib, ... }: {
  options.fonts.mono = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [
      # Berkeley Mono-inspired (was: locally installed TX-02). Term NF
      # build: box-drawing/arrows tuned to the cell, Nerd Font icons
      # included so symbols stop falling back to DejaVu/Zenbones.
      "IoskeleyMonoTerm Nerd Font Mono"
      "JetBrainsMono Nerd Font Mono"
      "Noto Color Emoji"
    ];
    description = "Ordered monospace font stack, primary first, then fallbacks";
  };
}
