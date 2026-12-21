# Declares the MCP servers that every agent on a host shares. The
# declarations use home-manager's programs.mcp.servers format. The module
# mcp.nix passes the set to programs.mcp. The file albedo-config.nix renders
# the same set into the image configuration. Albedo reads the type field as
# written. OpenCode computes the type field itself.
{
  lib,
  # Omits the secret-bearing servers when secretServers is false. A host
  # without secrets therefore declares the servers that need no secret and
  # does not declare the others.
  secretServers ? true,
}:
{
  outline = {
    type = "http";
    url = "https://outline.dolly-ruffe.ts.net/mcp";
  };
}
// lib.optionalAttrs secretServers {
  github = {
    type = "http";
    url = "https://api.githubcopilot.com/mcp/";
    headers = {
      Authorization = "Bearer {env:GITHUB_TOKEN}";
      X-MCP-Insiders = "true";
    };
  };

  kagi = {
    type = "http";
    url = "https://mcp.kagi.com/mcp";
    headers.Authorization = "Bearer {env:KAGI_API_KEY}";
    oauth = false;
    enabled = false;
  };
}
