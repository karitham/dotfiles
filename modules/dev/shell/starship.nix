{
  config,
  pkgs,
  lib,
  ...
}:
{
  config = lib.mkIf config.dev.enable {
    home.packages = [ pkgs.jj-starship ];
    programs.starship = {
      enable = true;
      settings = {
        format = lib.concatStringsSep "" [
          "$directory"
          "$nix_shell"
          "$custom"
          "$cmd_duration"
          "$line_break"
          "$character"
        ];
        nix_shell = {
          format = "[$symbol]($style)";
          # No U+FE0F after the snowflake: nu/reedline and zellij measure the
          # emoji-presentation `❄️` as two cells, wezterm measures the grapheme
          # as one, and the prompt line ends up shifted. `❄` is one cell in all
          # three.
          symbol = "❄ ";
        };
        custom = {
          jj = {
            when = "jj-starship detect";
            shell = [ "jj-starship" ];
            format = "$output ";
          };
        };
        git_branch = {
          disabled = true;
        };
        git_status = {
          disabled = true;
        };
      };
    };
  };
}
