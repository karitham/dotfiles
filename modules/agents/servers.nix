# MCP servers shared by every agent on a host, in home-manager's
# `programs.mcp.servers` shape. ./mcp.nix feeds them to `programs.mcp`;
# ./albedo-config.nix renders the same set into the image config.
# Albedo reads `type` as written; opencode recomputes it.
{
  lib,
  # Include servers that need a secret. Hosts without secrets keep them
  # declared and switched off.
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
