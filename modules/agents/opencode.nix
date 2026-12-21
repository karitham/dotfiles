# Configures OpenCode. This module declares the enable option, the wrapper
# that supplies the agent secrets, the resource-confined shell, the agents
# and commands under ./opencode, the shared MCP servers from
# programs.mcp.servers, and the settings for all of them.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.dev.opencode;

  # Points at the agents' decrypted secrets file from modules/agents/mcp.nix.
  # The wrapper sources the file when the file exists and skips the file when
  # it does not exist. OpenCode therefore starts on a machine where sops
  # cannot decrypt the file.
  opencodeEnvFile = config.dev.agents.envFile;

  # Reads the shared persona core from ./persona/core.md. The pair agent in
  # this module uses that core as its body. Albedo's direct persona uses the
  # same core with a models tail. Edit persona/core.md when the persona
  # changes. Do not copy the core into a file for one agent.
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

  # Puts systemd-run on the same exec line as the real OpenCode binary. A
  # --scope unit runs the command on its own line. systemd-run does not wrap
  # a later command. The trailing space separates the prefix from the binary
  # path, so the prefix must keep that space.
  systemdRunPrefix = lib.optionalString cfg.resourceLimits "${lib.getExe' pkgs.systemd "systemd-run"} --user --scope --quiet --same-dir --slice=${sliceName} -- ";

  # Serves as the shell entrypoint for OpenCode 2's shell tool. The script
  # runs the real shell inside a systemd user scope, so each tool command
  # runs in its own control group. The scope kills a runaway command with
  # the out-of-memory killer while the command stays inside its own control
  # group. Under CPU contention, the scope yields CPU time to the rest of the
  # system. When no user manager is reachable, the script falls back to an
  # unconfined shell, so OpenCode works on machines without systemd.
  #
  # The variable OPENCODE_SCOPED_SHELL names the real shell inside the scope.
  # The wrapper sets the same bash program as $SHELL, so the two values agree.
  #
  # This file writes the script by hand instead of using makeWrapper. The
  # systemd-run hand-off must be the exec itself. Lines that wrapProgram adds
  # with --run execute before the final exec, so wrapProgram cannot place the
  # hand-off correctly.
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

  # Wraps the OpenCode package. The wrapper hides the wrapped package's
  # version. Home-manager reads that version and selects its V2 code path
  # with programs.opencode.cli instead of the tui path.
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
      # Uses the same fast model as the other roles. The previous model, glm,
      # was too slow for this role, and a different model here keeps the model
      # pool varied.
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
        Run opencode in opencode.slice, whose memory, swap, and process-count
        limits contain anything the agent runs, including shell commands and
        MCP servers. Set false on hosts without a systemd user manager, where
        the slice cannot exist.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # Does not repeat the wrapper in home.packages. The setting
    # programs.opencode.package below installs the wrapper.

    # Configures OCR with the opencode-go provider. The configuration reuses
    # the opencode-go key from ~/.local/share/opencode/auth.json. The command
    # in api_key_cmd reads that key when OCR runs, so no secret enters the
    # Nix store. The endpoint and model match the values that
    # https://opencode.ai/docs/go/#endpoints documents.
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

    # Moves the built-in tools behind Code Mode. The V2 binary ships the
    # built-in tools as model-facing tools with codemode set to false. The
    # binary defers every other tool behind Code Mode. This plugin removes
    # the opt-outs, so execute, skill, subagent, and question remain on the
    # model-facing list. OpenCode loads the plugin from the global plugins
    # directory. A host disables the plugin with the setting
    # `settings.plugins = [ "-all-tools-codemode" ]`.
    xdg.configFile."opencode/plugins/all-tools-codemode.ts".source = ./opencode/plugins/all-tools-codemode.ts;

    # Confines everything OpenCode spawns to this slice. A scope inside the
    # slice runs OpenCode. Every shell command and MCP server that OpenCode
    # spawns inherits the slice limits. Cgroup v2 applies a parent ceiling to
    # the whole subtree. The kernel therefore throttles a runaway command and
    # kills that command inside its own control group.
    #
    # The values suit a desktop with 16G of memory and 16 cores. MemoryMax
    # kills a runaway command. MemoryHigh slows a build down instead of
    # killing it. CPUWeight and IOWeight yield CPU and IO time to interactive
    # work during contention. Neither weight caps throughput.
    #
    # The keys are systemd resource-control directives. On a slice unit,
    # those directives belong in the [Slice] section. A key that home-manager
    # does not declare lands in the unit exactly as written. An invented
    # sliceConfig key would therefore produce a literal [sliceConfig]
    # section. Systemd ignores that section.
    systemd.user.slices.opencode = lib.mkIf cfg.resourceLimits {
      Unit.Description = "OpenCode Slice";
      Slice = {
        MemoryMax = "8G";
        MemoryHigh = "6G";
        MemorySwapMax = "2G";
        # Limits the number of tasks so that a fork bomb cannot consume the
        # machine. Nix builds need far fewer tasks than this ceiling allows.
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
      # Declares every agent file under ./opencode/agents and adds the pair
      # agent. The let binding pairAgent above builds pair from the shared
      # persona core. No pair file exists in ./opencode/agents. pairAgent is
      # therefore the only definition of pair.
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
        # Runs tool commands in a systemd user scope. The binding
        # opencodeScopedShell above defines that scope.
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
            resource = "~/*"; # Allow access anywhere under the home directory.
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
