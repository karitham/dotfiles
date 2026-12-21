# Image config for hosts without home-manager: MCP servers (./servers.nix)
# and shared skills, installed by the seed script. Exposed as
# .#albedo-config and .#albedo-seed; the infra image carries both.
{
  lib,
  pkgs,
  self',
}:
let
  render = import ./lib.nix { inherit lib; };

  servers = import ./servers.nix { inherit lib; };

  skills = import ./agent-skills.nix { inherit pkgs self'; };

  fragment = pkgs.writeText "albedo-extensions.json" (
    builtins.toJSON {
      servers = lib.mapAttrs (_: render.toAlbedo) servers;
      enabled.mcp = true;
    }
  );

  # etc/albedo, so `contents = [ albedo-config ]` lands it at
  # /etc/albedo without renaming anything.
  config = pkgs.runCommandLocal "albedo-config" { } ''
    mkdir -p $out/etc/albedo
    cp ${fragment} $out/etc/albedo/extensions.json
    ln -s ${skills} $out/etc/albedo/skills
  '';
in
{
  inherit config;
  seed = import ./albedo-seed.nix {
    inherit lib pkgs;
    fragment = "${config}/etc/albedo/extensions.json";
    skills = "${config}/etc/albedo/skills";
  };
}
