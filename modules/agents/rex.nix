# Rex, the terminal multiplexer, through its own home-manager module: the `rex`
# CLI with its terminfo entry, and the personal server as a `rex` user service.
# The service keeps sessions alive between logins, and it is what a remote
# client (the Windows app, or `rex -S HOST`) attaches to.
{
  config,
  inputs,
  lib,
  ...
}:
let
  cfg = config.dev.rex;
in
{
  imports = [ inputs.rex.homeManagerModules.default ];

  options.dev.rex = {
    enable = lib.mkEnableOption "Rex, the terminal multiplexer, with its server";

    tailnetName = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "ozen-rex";
      description = ''
        Tailnet device name for the server's built-in Tailscale node, or null to
        leave the server on this machine's Unix socket alone.

        The node is Rex's own (tsnet), so the host needs no Tailscale daemon of
        its own for it. It answers at https://NAME.<tailnet>.ts.net, which needs
        MagicDNS and HTTPS certificates on the tailnet, and by default only the
        Tailscale account that enrolled the node may connect. The first start
        needs a sign-in: `rex server status` prints the link, unless the node
        was enrolled before. The name selects the saved identity, so changing it
        enrolls a different node.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # Rex's agent skill, vendored instead of installed by `rex skill setup`:
    # modules/agents/skills/rex/SKILL.md is byte-identical to the stub that
    # command writes (Rex 1.0.1, stub version 2), and ./skills.nix already links
    # that tree into ~/.agents/skills for every agent. The stub carries no
    # commands, only "run `rex __internal skill` and follow it", so it keeps
    # describing the installed CLI as Rex is upgraded. Refresh the copy if Rex
    # bumps its stub version: `HOME=$(mktemp -d) rex skill setup --agent codex`
    # writes the current one. Because it is not installed by Rex, `rex skill
    # setup --force` would overwrite the link; a switch puts it back.
    programs.rex = {
      enable = true;

      # ~/.ssh/config is written by hand here, not by programs.ssh, so the guard
      # would have nowhere to go. `rex terminfo setup` adds it to that file.
      sshGuard = false;
    };

    services.rex = {
      enable = true;

      tailscale = lib.mkIf (cfg.tailnetName != null) {
        enable = true;
        hostname = cfg.tailnetName;
      };
    };
  };
}
