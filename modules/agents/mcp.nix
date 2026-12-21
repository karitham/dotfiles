# Declares the shared MCP servers for home-manager hosts. The file
# servers.nix contains the server set. This module declares the decrypted
# secrets file and passes the set to programs.mcp. Both agents read
# programs.mcp.servers.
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
        description = "This host has a .sops.yaml key, so agent secrets decrypt. Turn it off to drop the servers that need a secret.";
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
      description = "Include the servers that need a secret. Turn it off and a host without secrets declares the remaining servers.";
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
