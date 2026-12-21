# dotfiles

Nix flake with the NixOS and home-manager configuration for five machines. Jujutsu (jj) is the version control system; never run git commands in this repository.

## Build and switch

Run these commands from the repository root:

```bash
nh os switch                                   # rebuild the current host (expects the checkout at ~/dotfiles)
nixos-rebuild switch --flake .#kiwi            # rebuild a named host
home-manager switch --flake .#kar@ozen         # switch only the home configuration (desktop and WSL hosts)
nix build .#wakuna-image                       # build the SD card image for wakuna
nix build .#albedo-config .#albedo-seed        # build Albedo's image configuration and seed script
nix run .#albedo-seed -- --help                # install that configuration into a home directory
nix fmt                                        # format the tree (nixfmt, nufmt, and the other treefmt formatters)
```

The first command rebuilds and switches the host that the command runs on. The second names the host explicitly. Home-manager switches apply only the user configuration, which suits iteration on a home without a system rebuild. The standalone home configurations are `kar@belaf`, `kar@kiwi`, and `kar@ozen`.

## Hosts

| Host   | Class   | Architecture | Notes                                                 |
| ------ | ------- | ------------ | ----------------------------------------------------- |
| kiwi   | desktop | x86_64       | Work laptop: Niri, Noctalia, YubiKey, work tag        |
| belaf  | desktop | x86_64       | Personal laptop: Niri, Secure Boot through Lanzaboote |
| ozen   | wsl     | x86_64       | Development environment inside Windows (NixOS-WSL)    |
| reg    | server  | x86_64       | Server: Tailscale, SSH, Bluesky PDS                   |
| wakuna | server  | aarch64      | ARM server: built and installed from an SD card image |

`systems/hosts.nix` lists every host once. `systems/default.nix` passes that list to easy-hosts, which builds a NixOS configuration per host, and `flake-parts.nix` generates the standalone home configurations from the same list.

## Configuration structure

`flake.nix` imports `flake-parts.nix`, which declares the supported systems, the custom packages in `pkgs/`, and the module exports. Each host picks a class (`desktop`, `server`, or `wsl`) and optional tags (`work`, `secureboot`). The class selects the matching group under `modules/`, and each tag adds a module from `modules/tags/`.

A feature module provides a NixOS part and a home-manager part. The `desktop.enable` option brings in the window manager, terminal, audio, and applications. `dev.enable` covers the shell, editor, version control, tools, OpenCode, and Docker.

- `modules/core.nix`, `modules/nix.nix`, and `modules/locale.nix` set the user, groups, Nix settings (Lix and the binary cache), and locale for every host.
- `modules/home/` holds the shared home-manager configuration.
- `modules/desktop/`, `modules/dev/`, `modules/server/`, and `modules/wsl/` hold the class-specific configuration.
- `modules/agents/` holds the shared agent configuration: the MCP servers, skills, and OpenCode and Albedo setup.
- `modules/hardware/` holds hardware configuration shared across hosts, and `modules/ninjaone.nix` covers the work-managed case.

Per-host files live in `systems/<host>/`. Most hosts have `default.nix` and `hardware.nix`; `home.nix` carries per-host home overrides, and `reg/` adds its PDS service and runbook.

## Agent configuration and MCP servers

`modules/agents/servers.nix` declares each MCP server once, in home-manager's `programs.mcp.servers` format. The module `modules/agents/mcp.nix` passes that set to `programs.mcp`, OpenCode imports it, and Albedo's home-manager module merges it into `$ALBEDO_HOME/extensions.json` during activation.

Hosts that do not use home-manager receive the same set through the image packages. `.#albedo-config` renders the servers and the shared skills under `/etc/albedo`. `.#albedo-seed` installs that tree into a home directory. The seed script merges the servers into the `extensions.json` file that Albedo already keeps. The Albedo image built in the infra repository includes both packages and runs the seed script before it starts the daemon.

## Secrets and the binary cache

Files in `secrets/` hold sops-nix secrets. The `.sops.yaml` file maps each file to the keys that may decrypt it: the SSH keys of ozen and kiwi, plus age keys that older secrets still use. New secrets encrypt for both key groups.

Every activation pushes the built system closure to the Attic cache at `nix-cache.karitham.dev/dotfiles` (`modules/nix.nix` starts that push). `flake.nix` lists the same cache as an extra substituter, so builds on these hosts pull from it.
