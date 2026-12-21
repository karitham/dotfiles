# Connects Rex to its own home-manager module. The module installs the
# rex CLI with its terminfo entry. The module also runs the personal server
# as a user service. The service keeps sessions alive between logins. A
# remote client attaches to the service: the Windows app, or a `rex -S HOST`
# command.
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
    # Vendors the agent skill instead of generating it with `rex skill setup`.
    # The file skills/rex/SKILL.md matches the stub that `rex skill setup`
    # writes for Rex 1.0.1 (stub version 2). The module skills.nix links the
    # vendored copy into ~/.agents/skills. The stub carries no commands of
    # its own. The stub tells the agent to run `rex __internal skill` and
    # follow the output. The vendored copy therefore keeps describing the
    # installed CLI as Rex moves forward. Refresh the copy when Rex bumps
    # the stub version. A `HOME=$(mktemp -d) rex skill setup --agent codex`
    # command writes the current stub. Rex did not install the vendored copy,
    # so `rex skill setup --force` would overwrite the link. The next switch
    # puts the link back.
    programs.rex = {
      enable = true;

      # Writes ~/.ssh/config by hand, so programs.ssh cannot host the rex
      # terminfo guard. The `rex terminfo setup` command adds the entry to
      # that file.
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
