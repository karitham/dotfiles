# Provides the coding-agent configuration that every agent on this host
# shares. The file servers.nix declares the MCP servers once in
# home-manager's programs.mcp.servers format. Each agent module converts
# that shared set into the format that its agent uses. Settings for one
# agent remain in that agent's module.
{ ... }: {
  imports = [
    ./albedo.nix
    ./mcp.nix
    ./opencode.nix
    ./rex.nix
    ./skills.nix
  ];
}
