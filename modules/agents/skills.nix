# Links the shared skills directory into ~/.agents/skills. OpenCode and
# Albedo both discover skills in that directory.
{
  config,
  lib,
  pkgs,
  self',
  ...
}:
{
  config = lib.mkIf config.dev.agents.enable {
    home.file.".agents/skills" = {
      source = import ./agent-skills.nix { inherit pkgs self'; };
      recursive = true;
    };
  };
}
