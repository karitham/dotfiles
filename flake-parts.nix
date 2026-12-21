{
  self,
  inputs,
  withSystem,
  lib,
  ...
}:
{
  systems = [
    "x86_64-linux"
    "aarch64-linux"
  ];

  imports = [ ./systems/default.nix ];

  perSystem =
    {
      pkgs,
      lib,
      self',
      ...
    }:
    let
      # This file builds Albedo's configuration and skills for hosts that do not
      # use home-manager. The infrastructure image includes both packages.
      albedoInstall = import ./modules/agents/albedo-config.nix { inherit lib pkgs self'; };
    in
    {
      packages =
        lib.packagesFromDirectoryRecursive {
          inherit (pkgs) callPackage;
          directory = ./pkgs;
        }
        // {
          albedo-config = albedoInstall.config;
          albedo-seed = albedoInstall.seed;
        };
      formatter = pkgs.treefmt;
      devShells.default = pkgs.mkShell {
        packages = with pkgs; [
          sops
          treefmt
          nixfmt
          nufmt
          oxfmt
        ];
      };
    };

  flake = {
    homeModules = {
      common = import ./modules/home/common.nix;
      dev = import ./modules/dev/home.nix;
      desktop = import ./modules/desktop/home.nix;
      work = import ./modules/tags/work-home.nix;
    };

    nixosModules = {
      dev = import ./modules/dev/nixos.nix;
      desktop = import ./modules/desktop/nixos.nix;
    };

    # Generates one standalone home-manager configuration per machine from
    # hosts.nix. The generated configurations use the same modules, per-host
    # files, and tags as the NixOS home-manager.users configurations.
    homeConfigurations =
      let
        hosts = import ./systems/hosts.nix;
        homeHosts = lib.filterAttrs (_: h: h.class == "desktop" || h.class == "wsl") hosts;

        # Imports nixpkgs once for each architecture and shares the result across
        # the standalone home configurations. The settings match modules/nix.nix,
        # so both paths resolve unfree packages in the same way.
        pkgsByArch = lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (
          system:
          import inputs.nixpkgs {
            inherit system;
            config = {
              allowUnfree = true;
              input-fonts.acceptLicense = true;
            };
          }
        );

        mkHome =
          name: host:
          withSystem "${host.arch}-linux" (
            { self', inputs', ... }:
            let
              pkgs = pkgsByArch."${host.arch}-linux";
            in
            inputs.home-manager.lib.homeManagerConfiguration {
              inherit pkgs;
              extraSpecialArgs = {
                inherit
                  inputs
                  inputs'
                  self
                  self'
                  ;
              };

              modules = [
                self.homeModules.common
                self.homeModules.dev
                # Sets the nix package explicitly because home-manager needs one to
                # generate nix.conf on this path. The NixOS path takes its package from
                # modules/nix.nix.
                { nix.package = pkgs.nix; }
              ]
              ++ lib.optionals (host.class == "desktop") [
                self.homeModules.desktop
                inputs.niri.homeModules.niri
                # Uses the same niri package that the NixOS desktop module uses.
                { programs.niri.package = pkgs.niri; }
              ]
              ++ lib.optionals (host.class == "wsl") [
                # Disables the OpenCode resource limits because WSL hosts have no systemd
                # user manager in which to run opencode.slice.
                { dev.opencode.resourceLimits = false; }
              ]
              ++ lib.optionals (builtins.elem "work" host.tags) [ self.homeModules.work ]
              # Adds the host's own home.nix file when the host has one.
              ++ lib.optionals (builtins.pathExists ./systems/${name}/home.nix) [ ./systems/${name}/home.nix ];
            }
          );
      in
      lib.mapAttrs' (name: host: lib.nameValuePair "kar@${name}" (mkHome name host)) homeHosts;
  };
}
