# Uses NAT networking in WSL. The file C:\Users\kar\.wslconfig sets the
# mode by hand, and NixOS does not manage that file. Mirrored networking
# would share one network namespace with Windows. The Windows and WSL
# Tailscale daemons would then contend for the same addresses and routes.
{ ... }: {
  # dev.gallant.local.enable = true;
  dev.albedo.enable = true;

  dev.rex = {
    enable = true;
    tailnetName = "ozen-rex";
  };
}
