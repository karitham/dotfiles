{
  config,
  inputs,
  lib,
  modulesPath,
  pkgs,
  ...
}:
let
  # Albedo runs as a system service here: the server class has no
  # home-manager, so the user-service module in modules/agents/albedo.nix
  # cannot apply. The daemon binary is the same one that module deploys.
  inherit (lib) mkOption types;
  albedoPkg = inputs.albedo.packages.${pkgs.stdenv.hostPlatform.system}.albedo;
  stateDir = "/var/lib/albedo";
  # The direct persona the home-manager wrapper installs as
  # ~/.albedo/personas/direct.md; wakuna has no home-manager, so the
  # albedo-persona unit below installs it into the daemon home instead.
  directPersona = pkgs.writeText "direct.md" (
    builtins.readFile ../../modules/agents/persona/core.md
    + "\n"
    + builtins.readFile ../../modules/agents/albedo/personas/direct-models.md
  );
  envPath = config.sops.secrets."agents/env".path;
in
{
  imports = [
    (modulesPath + "/installer/sd-card/sd-image-aarch64-installer.nix")
    inputs.sops-nix.nixosModules.sops
  ];

  options.wakuna.albedo.enable = mkOption {
    type = types.bool;
    default = true;
    description = ''
      Run the Albedo daemon as a system service with its home in
      /var/lib/albedo. The web gateway listens on loopback alone and
      Tailscale Serve publishes it on the MagicDNS name, so the browser
      gets an https origin and nothing else can reach the listener.
    '';
  };

  config = lib.mkMerge [
    {
      sdImage.compressImage = false;
      nixpkgs.hostPlatform = "aarch64-linux";
      system.stateVersion = "27.05";

      boot = {
        supportedFilesystems.zfs = lib.mkForce false;
        initrd.availableKernelModules = [
          "xhci_pci"
          "usbhid"
          "usb_storage"
        ];
      };

      # wakuna is wired first: aarch64 SD images get no DHCP by default, and
      # Wi-Fi needs credentials we do not bake into the image. Tailscale and
      # SSH both ride this link, so keep Ethernet automatic and leave Wi-Fi
      # to nmcli on the console if the cable ever has to go.
      networking = {
        hostName = "wakuna";
        # Plain assignment beats the aarch64 installer's default of false.
        useDHCP = lib.mkForce true;
        firewall.enable = true;
      };

      # Post-quantum SSH, made explicit: the hybrid ML-KEM-768 + X25519
      # key exchange (store-now-decrypt-later protection) first, the
      # classical fallback last so older clients still connect. Host keys
      # include the hybrid ML-DSA-44 + Ed25519 key alongside plain
      # Ed25519; pure ML-DSA-only does not exist in OpenSSH yet.
      services.openssh = {
        hostKeys = [
          {
            path = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
            type = "mldsa44-ed25519";
          }
          {
            path = "/etc/ssh/ssh_host_ed25519_key";
            type = "ed25519";
          }
        ];
        settings = {
          PermitRootLogin = "yes";
          KexAlgorithms = [
            "mlkem768x25519-sha256"
            "sntrup761x25519-sha512"
            "curve25519-sha256"
            "diffie-hellman-group-exchange-sha256"
          ];
          HostKeyAlgorithms = "ssh-mldsa44-ed25519,ssh-ed25519";
        };
      };

      # Headless enrollment: the auth key is a sops secret, read once at
      # `tailscale up`. Generate a reusable key in the Tailscale admin
      # console, store it as `tailscale_authkey=tskey-...` in
      # secrets/wakuna.env, and it enrolls on first boot with no interactive
      # login. Once enrolled the node key persists in /var/lib/tailscale,
      # so rebuilds do not re-authenticate.
      services.tailscale = {
        authKeyFile = config.sops.secrets."tailscale_authkey".path;
        extraUpFlags = [ "--accept-dns=false" ];
      };
      sops.secrets."tailscale_authkey" = {
        sopsFile = ../../secrets/wakuna.env;
        format = "dotenv";
        neededForUsers = true;
      };

      # Secrets decrypt with the Ed25519 host key, the same pattern `reg` uses.
      # age's SSH recipients are classical-only, so this is the known
      # non-PQ corner: migrate to a hybrid ML-KEM-768 age recipient
      # (age1pq1...) once the Pi has its own age identity. Add wakuna's
      # /etc/ssh/ssh_host_ed25519_key.pub to .sops.yaml and run
      # `sops updatekeys secrets/*.env` on the laptop before building.
      sops = {
        age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
        defaultSopsFile = ../../secrets/agents.env;
        secrets."agents/env" = {
          format = "dotenv";
          restartUnits = [ "albedo.service" ];
        };
      };

      # System user/group for the daemon. Dynamic users do not fit a
      # persistent home under /var/lib, so pin a static system account.
      users = {
        groups.albedo = { };
        users.albedo = {
          isSystemUser = true;
          group = "albedo";
          home = stateDir;
          createHome = true;
          description = "Albedo daemon";
        };
      };
      systemd.tmpfiles.rules = [
        "d ${stateDir} 0700 albedo albedo -"
        "d ${stateDir}/.albedo 0700 albedo albedo -"
      ];

      systemd.services.albedo = lib.mkIf config.wakuna.albedo.enable {
        description = "Albedo daemon";
        wantedBy = [ "multi-user.target" ];
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        # Mirror of upstream's home-manager daemon guards: refusals a restart
        # cannot fix (home in use, newer home) must stay failed, not loop.
        unitConfig = {
          StartLimitIntervalSec = 60;
          StartLimitBurst = 5;
        };
        serviceConfig = {
          User = "albedo";
          Group = "albedo";
          Environment = [
            "ALBEDO_HOME=${stateDir}/.albedo"
            "PATH=${
              lib.makeBinPath [
                pkgs.coreutils
                pkgs.jq
              ]
            }:/run/current-system/sw"
          ];
          EnvironmentFile = [ ("-" + envPath) ];
          ExecStart = "${lib.getExe' albedoPkg "albedo"} daemon --serve";
          Restart = "on-failure";
          RestartSec = 3;
          RestartPreventExitStatus = "75 78";
          TimeoutStopSec = 45;
          KillMode = "process";
          StandardOutput = "append:${stateDir}/.albedo/daemon.log";
          StandardError = "append:${stateDir}/.albedo/daemon.log";
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          ReadWritePaths = [ stateDir ];
        };
      };

      systemd.services.albedo-seed = lib.mkIf config.wakuna.albedo.enable {
        description = "Seed Albedo MCP config and skills into its home";
        wantedBy = [ "multi-user.target" ];
        before = [ "albedo.service" ];
        serviceConfig = {
          Type = "oneshot";
          User = "albedo";
          Group = "albedo";
          # The seed copies the Exa key from the environment into creds.json,
          # so it needs the decrypted secrets loaded like the daemon does.
          EnvironmentFile = [ ("-" + envPath) ];
          Environment = [
            "HOME=${stateDir}"
            "ALBEDO_HOME=${stateDir}/.albedo"
          ];
          ExecStart = lib.concatStringsSep " " [
            (lib.getExe' inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.albedo-seed "albedo-seed")
            "--home ${stateDir}"
          ];
          RemainAfterExit = true;
        };
      };

      # The direct persona (see directPersona above): the seed installs no
      # personas, so this copies it into the daemon home before the daemon
      # starts, mirroring the home-manager wrapper's home.file activation.
      systemd.services.albedo-persona = lib.mkIf config.wakuna.albedo.enable {
        description = "Install Albedo direct persona";
        wantedBy = [ "multi-user.target" ];
        before = [ "albedo.service" ];
        serviceConfig = {
          Type = "oneshot";
          User = "albedo";
          Group = "albedo";
          ExecStart = pkgs.writeShellScript "albedo-persona" (''
            install -d -m 700 ${stateDir}/.albedo/personas
            install -m 600 ${directPersona} ${stateDir}/.albedo/personas/direct.md
          '');
          RemainAfterExit = true;
        };
      };

      systemd.services.albedo-web = lib.mkIf config.wakuna.albedo.enable {
        description = "Albedo web gateway";
        wantedBy = [ "multi-user.target" ];
        after = [
          "albedo.service"
          "tailscaled.service"
        ];
        wants = [ "albedo.service" ];
        serviceConfig = {
          User = "albedo";
          Group = "albedo";
          Environment = [
            "ALBEDO_HOME=${stateDir}/.albedo"
            "PATH=${
              lib.makeBinPath [
                pkgs.coreutils
                pkgs.jq
              ]
            }:/run/current-system/sw"
          ];
          ExecStart = "${lib.getExe' albedoPkg "albedo-web"} --foreground --service --no-open --bind-url=http://127.0.0.1:4317 --port 4317 --tailnet-https";
          Restart = "on-failure";
          RestartSec = 3;
          KillMode = "process";
          StandardOutput = "append:${stateDir}/.albedo/web.log";
          StandardError = "append:${stateDir}/.albedo/web.log";
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          ReadWritePaths = [ stateDir ];
        };
      };

      # No separate serve unit: `albedo-web --tailnet-https` claims the
      # tailnet's https:443 root itself and releases it on stop.
    }
  ];
}
