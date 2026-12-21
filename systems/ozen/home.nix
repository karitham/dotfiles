# WSL NAT networking. Mirrored mode shares one namespace with Windows, so
# Windows Tailscale and WSL tailscaled fight over addresses and routes.
# Set in C:\Users\kar\.wslconfig by hand; NixOS does not own it.
{ ... }: {
  # dev.gallant.local.enable = true;
  dev.albedo.enable = true;

  dev.rex = {
    enable = true;
    tailnetName = "ozen-rex";
  };
}
