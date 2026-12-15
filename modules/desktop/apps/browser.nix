{
  lib,
  config,
  inputs',
  ...
}:
{
  config = lib.mkIf config.desktop.enable {
    home.packages = [ inputs'.helium.packages.default ];

    # The chrome-devtools MCP would otherwise hunt for a Chrome, and this
    # machine has none.
    dev.agents.mcpBrowser = lib.mkDefault inputs'.helium.packages.default;
  };
}
