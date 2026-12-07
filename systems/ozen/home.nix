# ozen runs under WSL with mirrored networking, so the distro shares Windows'
# loopback and reaches the Helium instance that is already open. Attach to it
# rather than letting the MCP start its own browser: the point is the logged-in
# session, not a blank profile.
#
# DevToolsActivePort is written by Helium at every launch and holds the CDP port
# on line 1 and /devtools/browser/<uuid> on line 2. The uuid changes on each
# start, so the path is read at connect time instead of pinned here.
{ ... }: {
  dev.agents.attachBrowser = "/mnt/c/Users/kar/AppData/Local/imput/Helium/User Data/DevToolsActivePort";
  # dev.gallant.local.enable = true;
  dev.albedo.enable = true;

  dev.rex = {
    enable = true;
    tailnetName = "ozen-rex";
  };

  # eth1 under WSL's mirrored networking carries an MTU of 1280, below the 1360
  # bytes a Tailscale WireGuard packet needs, so the node's connections would
  # fragment and stall. tsnet reads TS_DEBUG_MTU.
  services.rex.environment.TS_DEBUG_MTU = "1200";
}
