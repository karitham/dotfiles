# Installs the MCP servers, the shared skills, and the Exa key from this
# flake into a home directory. The script copies the Exa key only when
# EXA_API_KEY is set in the environment. Hosts that use home-manager do not
# run this script because the home-manager module merges the same servers
# during activation.
{
  lib,
  pkgs,
  # Sets the default fragment and skills paths. The --fragment and --skills
  # options override those defaults.
  fragment,
  skills ? null,
}:
pkgs.writeShellApplication {
  name = "albedo-seed";
  runtimeInputs = [
    pkgs.coreutils
    pkgs.jq
  ];
  text = ''
    fragment=${lib.escapeShellArg "${fragment}"}
    skills_root=${lib.escapeShellArg (if skills == null then "" else "${skills}")}
    home="''${HOME:-/root}"
    dry_run=""

    usage() {
      printf '%s\n\n' 'Install the albedo configuration built with this script into a home.'
      printf '%s\n' 'albedo-seed [--home DIR] [--fragment FILE] [--skills DIR] [--dry-run]'
      printf '\n%s\n' \
        '  --home DIR      home to write into (default: the HOME variable, then /root)' \
        '  --fragment FILE extensions.json fragment to merge (default: the one built with this script)' \
        '  --skills DIR    skills to link into ~/.agents/skills (default: the ones built with this script; empty for none)' \
        '  --dry-run       print each command instead of running it'
    }

    while [ $# -gt 0 ]; do
      case "$1" in
        --home) home="$2"; shift 2 ;;
        --fragment) fragment="$2"; shift 2 ;;
        --skills) skills_root="$2"; shift 2 ;;
        --dry-run) dry_run=1; shift ;;
        -h | --help) usage; exit 0 ;;
        *)
          printf 'albedo-seed: unknown argument: %s\n' "$1" >&2
          usage >&2
          exit 2
          ;;
      esac
    done

    run() {
      if [ -n "$dry_run" ]; then
        printf '+ %s\n' "$*"
      else
        "$@"
      fi
    }

    work="$(mktemp -d)"
    trap 'rm -rf "$work"' EXIT

    target="$home/.albedo/extensions.json"
    creds="$home/.albedo/creds.json"

    run install -d -m 700 "$home/.albedo"

    if [ -r "$target" ]; then
      cp "$target" "$work/extensions.json"
    else
      printf '{}\n' > "$work/extensions.json"
    fi

    # Merges the fragment into the installed extensions.json. A key in the
    # fragment replaces the same key in the installed file. Keys that the
    # fragment does not define keep the values albedo wrote, including
    # servers albedo added itself, servers a user turned off in /mcp, and the
    # settings documents. A server that this flake no longer declares keeps
    # its entry. Home-manager hosts behave the same way.
    jq --slurpfile f "$fragment" \
      '.mcp.servers = ((.mcp.servers // {}) * ($f[0].servers // {}))
       | .enabled = ((.enabled // {}) * ($f[0].enabled // {}))' \
      "$work/extensions.json" > "$work/merged.json"
    chmod 600 "$work/merged.json"
    installed="$(jq -r '(.mcp.servers // {}) | keys | join(", ")' "$work/merged.json")"
    run mv -f "$work/merged.json" "$target"

    # Copies EXA_API_KEY into creds.json because Exa reads its key from that
    # file and does not read the environment. The home-manager activation
    # calls the same function in albedo-exa-key.sh.
    # shellcheck disable=SC1091
    source ${./albedo-exa-key.sh}
    albedo_exa_key "$creds" run

    # Creates one symbolic link for each skill. A skill that a user added by
    # hand remains in place. The next run links a skill that moved in the
    # flake. When the skills directory is itself a symbolic link,
    # home-manager owns that directory. This script leaves that directory
    # unchanged.
    if [ -n "$skills_root" ] && [ -d "$skills_root" ]; then
      if [ -L "$home/.agents/skills" ]; then
        printf 'albedo-seed: %s is a symlink, leaving the skills to it\n' "$home/.agents/skills"
      else
        run install -d -m 755 "$home/.agents/skills"
        for skill in "$skills_root"/*; do
          [ -e "$skill" ] || continue
          name="$(basename "$skill")"
          if [ -e "$home/.agents/skills/$name" ] && [ ! -L "$home/.agents/skills/$name" ]; then
            printf 'albedo-seed: %s exists and is not a link, leaving it\n' "$home/.agents/skills/$name" >&2
            continue
          fi
          run ln -sfnT "$skill" "$home/.agents/skills/$name"
        done
      fi
    fi

    printf 'albedo-seed: %s -> %s\n' "$installed" "$target"
  '';
}
