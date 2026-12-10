# reg runbook

reg is a QEMU guest: 2 vCPU, about 1 GiB of RAM, 45 GiB of disk. It runs the
bluesky PDS for `0xf.fr` behind nginx and ACME, an atuin server, and tailscale.
Do not build on it. The RAM is not enough to evaluate the flake or to compile
anything; build on a workstation and ship the closure.

## Disk layout

```
sda1   46.5G  ext4  /
sda15   106M  vfat  /boot (the ESP)
```

`sda1` starts at the sector where `sda15` ends, and the disk has no space after
`sda1`, so the ESP cannot grow.

GRUB copies the kernel and initrd onto the ESP whenever the ESP is on a
different filesystem than `/nix/store`. `install-grub.pl` tests this with
`st_dev`, and it is true for every EFI install, so mounting the ESP elsewhere
does not avoid the copies. It also copies the new pair before pruning the old
one, which makes the peak two generations.

One pair is about 42 MiB, most of it initrd. `hardware.nix` therefore sets
`boot.loader.grub.configurationLimit = 1`: the ESP holds one generation. Raise
it only after shrinking the initrd with `boot.initrd.includeDefaultModules`,
otherwise the bootloader install fails with `No space left on device`.

## Updating

Build the toplevel on the workstation, from the flake root:

```bash
system=$(nix build --no-link --print-out-paths \
  '.#nixosConfigurations.reg.config.system.build.toplevel')
```

Copy it to the host. A large nixpkgs jump is about 2 GiB and takes ten minutes
over tailscale.

```bash
nix copy --to ssh://root@reg "$system"
```

Inspect the units the switch will restart:

```bash
ssh root@reg "$system/bin/switch-to-configuration dry-activate"
```

Switch from a transient unit. The switch restarts `sshd`, `tailscaled` and
`dhcpcd`, so a switch started from the ssh session dies with
`D-Bus connection terminated` partway through while the unit keeps running.

```bash
ssh root@reg "systemd-run --unit=reg-switch --collect --no-block \
  --property=Type=oneshot \
  --property=StandardOutput=append:/root/switch.log \
  --property=StandardError=append:/root/switch.log \
  /bin/sh -c '
    export PATH=/run/current-system/sw/bin
    nix-env -p /nix/var/nix/profiles/system --set $system
    nix-env -p /nix/var/nix/profiles/system --delete-generations old
    /nix/var/nix/profiles/system/bin/switch-to-configuration switch
    echo \$? > /root/switch.status'"
```

The transient unit has its own `PATH`, so `nix-env` needs the prefix above.
`switch-to-configuration switch` installs GRUB as part of the activation; there
is no separate `nixos-rebuild boot` step. Start a fresh `ssh` after a few
seconds and read the result:

```bash
ssh root@reg 'cat /root/switch.status; tail -30 /root/switch.log'
```

Reboot only when the kernel or systemd changed. The dry-activate output says
when it will restart systemd.

## Verifying

```bash
ssh root@reg '
  nixos-version
  uname -r
  systemctl reset-failed
  systemctl --failed --no-pager
  df -h /boot / --output=avail,used
  curl -s localhost:3000/xrpc/_health'
```

`systemctl reset-failed` clears the session scope that the switch kills. An
empty `--failed` list and a `_health` answer mean the host is back.

## Rollback

GRUB lists one generation, so there is no boot-time fallback. The previous
closure stays in the store until a garbage collection. To go back, build the
previous revision on the workstation, copy it, and run the switch above
against that path. `nix.gc` deletes generations older than 14 days.

## PDS

Configuration lives in `pds.nix`: one nginx virtual host per domain, ACME
through cloudflare, and the PDS itself. The nixpkgs package bundles
`@atproto/pds`; print the version with

```bash
nix eval --raw .#nixosConfigurations.reg.config.services.bluesky-pds.package.version
```

Spaces are part of the PDS rather than an option: from `@atproto/pds` 0.6.0 the
`com.atproto.space.*` routes are always mounted, and there is no enable flag.
The routes are live when they answer `401 AuthMissing` instead of `404`:

```bash
curl -s -o /dev/null -w '%{http_code}\n' localhost:3000/xrpc/com.atproto.space.listSpaces
```

`_health` reports the spaces migration for the accounts on the host:

```bash
curl -s localhost:3000/xrpc/_health
# {"version":"…","spacesMigration":{"publisher":"waiting","total":1,
#  "storesMigrated":1,"keysPublished":0,"failing":0}}
```

The migration adds an `#atproto_kem` key to each account's DID document, after
a random delay within a day. The deadline is stored in the database and
survives a reboot; the `pds:spaces-migration` log line names it under
`publishStartAt`. `keysPublished` reaches `total` when it is done, and nothing
needs to happen by hand.

Admin endpoints take HTTP Basic auth, user `admin` and the password from the
sops file. To ask whether an account can publish its key, without changing its
DID document:

```bash
PW=$(sed -n 's/^PDS_ADMIN_PASSWORD=//p' /run/secrets/pds)
curl -s -u "admin:$PW" -H 'content-type: application/json' \
  -d '{"did":"did:plc:…"}' \
  http://localhost:3000/xrpc/internal.pds.checkSpacesMigration
```

`unpublishableReason` is absent when the host holds the rotation key and the
signing key. `did-web` and `rotation-key-not-held` mean it never will.

PDS data lives in `/var/lib/pds` and is small. Copy it aside before a version
change:

```bash
ssh root@reg 'tar czf /root/pds-backup-$(date +%F).tgz -C /var/lib pds'
```

## Troubleshooting

- `No space left on device` from `grub-install`: the ESP is full. Remove the
  `/boot/kernels` files that no current generation references, and confirm
  `configurationLimit`.
- `D-Bus connection terminated`: the switch was started from an interactive
  ssh session and the session lost `sshd` or dbus. The transient unit finishes
  on its own; read `/root/switch.log`.
- `nix-env: command not found` in a transient unit: the unit `PATH` is empty.
  Use `/run/current-system/sw/bin/nix-env` or set `PATH` as above.
- PDS unhealthy after an update: `journalctl -u bluesky-pds -b -p err`, then
  `_health`. The database is sqlite under `/var/lib/pds`; restore the backup
  from the section above if a migration fails.
