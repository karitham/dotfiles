# Provides Albedo's configuration and skills for hosts that do not use
# home-manager. The seed script installs both into a home directory. The
# infrastructure image includes both packages.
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

  # Puts the files under etc/albedo. An image that includes this package
  # in its contents receives them under /etc/albedo.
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
