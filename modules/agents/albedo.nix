# Installs Albedo through its own home-manager module. The module installs
# the client package and runs the daemon as a user service. During
# activation the module merges the shared MCP servers from servers.nix into
# extensions.json.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  albedo = config.dev.albedo;
  cfg = config.dev.agents;

  creds = "${config.home.homeDirectory}/.albedo/creds.json";
  keyPath = lib.makeBinPath [
    pkgs.coreutils
    pkgs.jq
  ];

  # Stores the hash of the secrets file that the running daemon used when it
  # started. During activation, this module compares the current hash with
  # the stored hash. A rewrite with identical contents therefore does not
  # look like a token rotation.
  envFingerprint = "${config.xdg.stateHome}/albedo/mcp-environment.sha256";
in
{
  imports = [ inputs.albedo.homeModules.default ];

  options.dev.albedo.enable = lib.mkEnableOption "the Albedo coding agent";

  config = lib.mkIf albedo.enable {
    programs.albedo.enable = true;

    # Uses servers.nix as the single declaration of every server for every
    # agent. The Albedo module reads a token from an
    # Authorization = "Bearer {env:TOKEN}" header and records the token
    # name in bearerTokenEnvVar. The secret-bearing servers therefore need
    # no second Albedo-shaped declaration in this file.
    services.albedo = {
      enable = true;
      enableMcpIntegration = true;

      # Listens on loopback. The command tailscale serve publishes that
      # listener under this machine's MagicDNS name, which gives the browser
      # an https origin. Notifications and the clipboard need an https origin,
      # and no other client can reach the loopback listener. A host without
      # a tailnet sets tailnetHttps to false and sets bindURL and
      # allowedNetworks to the addresses that the host should serve.
      web = {
        enable = lib.mkDefault true;
        bindURL = lib.mkDefault "http://127.0.0.1:4317";
        tailnetHttps = lib.mkDefault true;
      };
    };

    # Gives the service the decrypted dotenv file because the daemon reads its
    # environment once when it starts. A shell that holds the secrets cannot
    # pass them to the already-running daemon. The unit waits for
    # sops-nix.service because sops-nix writes the file at login. Nix
    # requires the file. Without it, the daemon connects to no server that
    # names a token and reports an error for each such server.
    systemd.user.services.albedo = lib.mkIf cfg.sops.enable {
      Unit = {
        Wants = [ "sops-nix.service" ];
        After = [ "sops-nix.service" ];
      };
      Service.EnvironmentFile = "${cfg.envFile}";
    };

    # Restarts the daemon in this activation when the decrypted secrets change.
    # sops-nix rewrites the dotenv file on every activation, and systemd
    # restarts a unit only when the unit text changes. A rotated token would
    # otherwise never reach the running daemon. This activation compares the
    # file contents with the fingerprint file and restarts the daemon only
    # after a change, so an unchanged file does not interrupt a turn. The
    # fingerprint file contains a hash rather than a secret.
    home.activation.albedoEnvFingerprint = lib.mkIf cfg.sops.enable (
      lib.hm.dag.entryAfter [ "writeBoundary" "sops-nix" ] ''
        (
        export PATH=${keyPath}:$PATH
        export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

        env_file=${lib.escapeShellArg cfg.envFile}
        fingerprint=${lib.escapeShellArg envFingerprint}

        if [ ! -r "$env_file" ]; then
          warnEcho "The agents' secrets are missing at $env_file; albedo cannot start until they exist."
        else
          install -d -m 700 "$(dirname "$fingerprint")"
          current="$(sha256sum "$env_file" | cut -d' ' -f1)"
          if [ "$current" != "$(cat "$fingerprint" 2>/dev/null || true)" ]; then
            (umask 077 && printf '%s\n' "$current" > "$fingerprint")
            # Uses try-restart, which does nothing when the daemon is stopped.
            # The next start reads the new secrets file.
            ${config.systemd.user.systemctlPath} --user try-restart albedo.service ||
              warnEcho "albedo did not restart; restart it to pick up the new secrets."
          fi
        fi
        )
      ''
    );

    # Writes the direct persona from the shared persona core in
    # persona/core.md and the Albedo models tail in
    # albedo/personas/direct-models.md. The same core forms the body of
    # OpenCode's pair agent. The daemon imports this persona from
    # ~/.albedo/personas/ when the user reloads personas. This module does
    # not manage the upf-specific direct persona on this machine.
    home.file.".albedo/personas/direct.md".text =
      builtins.readFile ./persona/core.md + "\n" + builtins.readFile ./albedo/personas/direct-models.md;

    # Copies the Exa key from the decrypted secrets into creds.json. Exa
    # reads its key from that file and does not read the environment. The
    # Albedo module manages the settings documents and does not manage
    # creds.json. This activation runs in a subshell so that sourcing the
    # secrets does not affect the other activation steps.
    home.activation.albedoExaKey = lib.mkIf cfg.sops.enable (
      lib.hm.dag.entryAfter [ "writeBoundary" "sops-nix" ] ''
        (
        export PATH=${keyPath}:$PATH
        # shellcheck disable=SC1091
        source ${./albedo-exa-key.sh}

        set -a
        # shellcheck disable=SC1091
        if [ -f "${cfg.envFile}" ]; then . "${cfg.envFile}"; fi
        set +a

        albedo_exa_key ${lib.escapeShellArg creds}
        )
      ''
    );
  };
}
