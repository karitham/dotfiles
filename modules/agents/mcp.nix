# Shared MCP servers (./servers.nix) for home-manager hosts: the secrets
# they read and the `programs.mcp` declaration both agents consume.
{
  config,
  inputs,
  lib,
  self',
  ...
}:
let
  cfg = config.dev.agents;

  servers = import ./servers.nix {
    inherit lib;
    inherit (cfg) secretServers;
  };
in
{
  imports = [ inputs.sops-nix.homeManagerModules.sops ];

  options.dev.agents = {
    enable = lib.mkEnableOption "shared coding-agent configuration";

    sops = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "This host has a .sops.yaml key, so agent secrets decrypt. Off drops secret-bearing servers.";
      };
    };

    envFile = lib.mkOption {
      type = lib.types.path;
      readOnly = true;
      default = lib.attrByPath [ "agents/env" "path" ] "/dev/null" config.sops.secrets;
      description = "Decrypted dotenv holding the agents' secrets.";
    };

    secretServers = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Include servers that need a secret. Hosts without secrets keep them declared, switched off.";
    };
  };

  config = {
    dev.agents.enable = lib.mkDefault true;
    dev.agents.secretServers = lib.mkDefault cfg.sops.enable;

    sops.secrets."agents/env" = lib.mkIf cfg.sops.enable {
      sopsFile = ../../secrets/agents.env;
      format = "dotenv";
    };

    programs.mcp = lib.mkIf cfg.enable {
      enable = true;
      inherit servers;
    };
  };
}
