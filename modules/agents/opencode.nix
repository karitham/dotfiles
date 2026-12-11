# OpenCode, the agent: the switch that turns it on, the wrapper that carries the
# agent secrets, the resource-confined shell, and everything else it is given —
# the agents and commands under ./opencode, the MCP servers from
# `programs.mcp.servers` (./mcp.nix), and the settings that shape them.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.dev.opencode;

  # The agents' decrypted secrets (modules/agents/mcp.nix). The wrapper uses
  # `[ -f ... ]` to skip if missing, so opencode always starts even on machines
  # where sops can't decrypt.
  opencodeEnvFile = config.dev.agents.envFile;

  # The shared persona core: pair's body here, and (plus a models tail)
  # Albedo's direct persona. One voice in both harnesses; edit the core
  # in ./persona/core.md, never copy it into a harness-specific file.
  personaCore = builtins.readFile ./persona/core.md;

  pairAgent = ''
    ---
    description: >
      Pair-programming agent. Works from the code and the evidence: models the
      change, makes the smallest change that fits, verifies it, and reviews the
      diff before calling it done.
    mode: primary
    permission:
      "*": allow
      "todo*": deny
    ---
  ''
  + personaCore;

  sliceName = "opencode.slice";

  # systemd-run has to hand off the real binary on the same exec line; as a
  # --scope it runs that command, it does not wrap a later one. The trailing
  # space is load-bearing.
  systemdRunPrefix = lib.optionalString cfg.resourceLimits "${lib.getExe' pkgs.systemd "systemd-run"} --user --scope --quiet --same-dir --slice=${sliceName} -- ";

  # Hand-written rather than makeWrapper: the systemd-run hand-off has to be the
  # exec itself, and wrapProgram --run lines land before the final exec.
  # Shell entrypoint for OpenCode 2's shell tool. Wraps the real shell in a
  # systemd user scope so each tool command gets its own cgroup: a runaway is
  # OOM-killed in isolation, and under CPU contention it yields to the rest of
  # the system. Falls back to an unconfined shell when no user manager is
  # reachable, so it cannot break machines without systemd.
  #
  # OPENCODE_SCOPED_SHELL pins the real shell to the same bash the opencode
  # wrapper sets as $SHELL, so the two stay consistent.
  opencodeScopedShell = pkgs.writeShellApplication {
    name = "opencode-scoped-shell";
    runtimeInputs = [
      pkgs.bash
      pkgs.systemd
    ];
    text = ''
      export OPENCODE_SCOPED_SHELL=${lib.getExe pkgs.bash}
    ''
    + builtins.readFile ./opencode/shell-scoped.sh;
  };

  # The wrapper hides the package's own version, which home-manager reads to
  # pick its V2 code path (programs.opencode.cli instead of tui).
  opencodePkg =
    pkg:
    pkgs.writeShellApplication {
      name = "opencode";
      meta = pkg.meta or { };
      passthru = pkg.passthru or { };
      derivationArgs.version = pkg.version;
      text = ''
        # shellcheck disable=SC1091
        if [ -f "${opencodeEnvFile}" ]; then set -a; . "${opencodeEnvFile}"; set +a; fi

        export OPENCODE_DISABLE_LSP_DOWNLOAD=true
        export OPENCODE_DISABLE_AUTOUPDATE=true
        export OPENCODE_EXPERIMENTAL_MARKDOWN=true
        export OPENCODE_ENABLE_EXA=true
        export SHELL=${lib.getExe pkgs.bash}

        exec ${systemdRunPrefix}${lib.getExe pkg} "$@"
      '';
    };

in
{
  options.dev.opencode = {
    enable = lib.mkEnableOption "OpenCode AI-assisted development environment";
    enableMcp = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Import the shared programs.mcp.servers (./mcp.nix) into this client's own MCP configuration.";
    };
    theme = lib.mkOption {
      type = lib.types.str;
      default = "catppuccin-macchiato";
      description = "OpenCode theme";
    };
    modelFast = lib.mkOption {
      type = lib.types.str;
      default = "opencode-go/deepseek-v4.1-flash";
    };
    modelSmart = lib.mkOption {
      type = lib.types.str;
      default = "opencode-go/deepseek-v4.1-flash";
    };
    modelAdversarial = lib.mkOption {
      type = lib.types.str;
      # used to be glm but it's way too slow. I'd prefer to diversify but it is what it is
      default = "opencode-go/deepseek-v4.1-flash";
    };
    plugins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        OpenCode V2 `plugins` entries: npm package names or paths to a local
        plugin directory. V2-only; the V1 `opencode` binary ignores this key.
        Set to `[ ]` on hosts without the referenced plugin.
      '';
    };
    resourceLimits = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Run opencode in opencode.slice, whose memory, swap and process-count
        limits contain anything the agent runs, including shell commands and MCP
        servers. Set false on hosts without a systemd user manager, where the
        slice cannot exist.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # `programs.opencode.package` below already installs this wrapper, so it is
    # not repeated in home.packages.

    # OCR config: single source of truth, reuses the opencode-go auth
    # already present in ~/.local/share/opencode/auth.json. The api_key is
    # resolved via api_key_cmd so no secret lands in the nix store.
    # Endpoint + model verified against https://opencode.ai/docs/go/#endpoints
    home.file.".opencodereview/config.json".text = builtins.toJSON {
      provider = "opencode-go";
      custom_providers = {
        "opencode-go" = {
          url = "https://opencode.ai/zen/go/v1";
          protocol = "openai";
          model = cfg.modelSmart;
          api_key_cmd = "${lib.getExe pkgs.jq} -r '.[\"opencode-go\"].key' ${config.home.homeDirectory}/.local/share/opencode/auth.json";
        };
      };
    };

    # The V2 binary ships the built-in tools as native, model-facing tools
    # (`codemode: false`); everything else is deferred behind Code Mode. This
    # plugin flips the built-ins into Code Mode, so the model-facing list
    # collapses to `execute`, `skill` and `subagent`, and every other tool is
    # callable from inside a Code Mode program. It is discovered from the global
    # `plugins/` directory; disable it per host with
    # `settings.plugins = [ "-all-tools-codemode" ]`.
    xdg.configFile."opencode/plugins/all-tools-codemode.ts".source = ./opencode/plugins/all-tools-codemode.ts;

    # opencode runs in a scope inside this slice, so everything it spawns (shell
    # commands, MCP servers) inherits these limits. cgroup v2 applies a
    # parent's ceiling to the whole subtree, which is what contains a runaway
    # command: it is throttled and killed inside its own cgroup instead of the
    # kernel OOM killer picking a victim elsewhere on the machine.
    #
    # Sized for a 16G/16-core desktop. MemoryMax is the load-bearing one;
    # MemoryHigh makes builds slow down rather than die. CPU/IO weights yield to
    # interactive work under contention without capping throughput.
    #
    # Keys are systemd's own: on a slice unit the resource-control directives live
    # in [Slice]. Anything that isn't a declared home-manager option lands in the
    # unit verbatim, so a made-up `sliceConfig` key would render as a literal
    # `[sliceConfig]` section that systemd ignores.
    systemd.user.slices.opencode = lib.mkIf cfg.resourceLimits {
      Unit.Description = "OpenCode Slice";
      Slice = {
        MemoryMax = "8G";
        MemoryHigh = "6G";
        MemorySwapMax = "2G";
        # Bound fork bombs; nix builds need nowhere near this.
        TasksMax = "8192";
        CPUWeight = "50";
        IOWeight = "50";
      };
    };

    programs.opencode = {
      enable = true;
      package = opencodePkg pkgs.opencode;
      enableMcpIntegration = cfg.enableMcp;
      commands = (
        lib.mapAttrs' (name: _: lib.nameValuePair (lib.removeSuffix ".md" name) (./opencode/commands + "/${name}")) (
          lib.filterAttrs (n: v: v == "regular" && lib.hasSuffix ".md" n) (builtins.readDir ./opencode/commands)
        )
      );
      # Every agent file under ./opencode/agents, plus pair composed
      # above from the shared persona core (its file no longer lives in
      # that directory; pairAgent in the let block is the only pair).
      agents =
        (lib.mapAttrs' (name: _: lib.nameValuePair (lib.removeSuffix ".md" name) (./opencode/agents + "/${name}")) (
          lib.filterAttrs (n: v: v == "regular" && lib.hasSuffix ".md" n) (builtins.readDir ./opencode/agents)
        ))
        // {
          pair = pairAgent;
        };
      cli = {
        theme.name = cfg.theme;
      };
      settings = {
        lsp = false;
        default_agent = "pair";
        # Run tool commands in a systemd user scope (see opencodeScopedShell).
        shell = lib.getExe opencodeScopedShell;
        agents = {
          pair.model = cfg.modelSmart;
          reviewer.model = cfg.modelAdversarial;
          suckless.model = cfg.modelAdversarial;
          taste.model = cfg.modelFast;
          explore.model = cfg.modelFast;
        };
        formatter = {
          nixfmt = {
            command = [
              "nixfmt"
              "-s"
              "-w"
              "120"
              "$FILE"
            ];
            extensions = [ ".nix" ];
          };
          gofmt = {
            disabled = true;
          };
          goimports = {
            command = [
              "goimports"
              "-w"
              "$FILE"
            ];
            extensions = [ ".go" ];
          };
          sql-formatter = {
            command = [
              "sql-formatter"
              "-c"
              (builtins.toJSON {
                keywordCase = "upper";
                functionCase = "upper";
                dataTypeCase = "upper";
                identifierCase = "lower";
                language = "postgresql";
                expressionWidth = 80;
                tabWidth = 2;
              })
              "$FILE"
            ];
            extensions = [ ".sql" ];
          };
          nufmt = {
            command = [
              "nufmt"
              "--stdin"
            ];
            extensions = [ ".nu" ];
          };
        };
        permissions = [
          {
            action = "todoread";
            resource = "*";
            effect = "deny";
          }
          {
            action = "todowrite";
            resource = "*";
            effect = "deny";
          }
          {
            action = "external_directory";
            resource = "~/*"; # yolo.
            effect = "allow";
          }
          {
            action = "external_directory";
            resource = "/tmp/*";
            effect = "allow";
          }
        ];
      }
      // lib.optionalAttrs (cfg.plugins != [ ]) { inherit (cfg) plugins; };
    };
  };
}
