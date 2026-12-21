# Converts each shared server from servers.nix into the format that Albedo
# uses. Image hosts without home-manager need this conversion.
{ lib }:
let
  # Matches the `Bearer {env:TOKEN}` spelling that other clients accept in
  # the Authorization header. Albedo does not expand header values. Albedo
  # reads the token name from bearerTokenEnvVar and takes the token value
  # from the daemon's environment. The conversion therefore moves the token
  # out of the header.
  bearerPattern = "[Bb]earer [{]env:([A-Za-z_][A-Za-z0-9_]*)[}]";
  isBearer = value: builtins.isString value && builtins.match bearerPattern value != null;
  bearer =
    server:
    let
      headers = server.headers or { };
      named = lib.filter (name: lib.toLower name == "authorization" && isBearer headers.${name}) (lib.attrNames headers);
    in
    if named == [ ] then
      null
    else
      {
        name = builtins.head named;
        variable = builtins.head (builtins.match bearerPattern headers.${builtins.head named});
      };
in
{
  toAlbedo =
    server:
    let
      token = bearer server;
      # Removes the Authorization header because bearerTokenEnvVar now carries
      # the token. Albedo cannot send the header in its written form because
      # it has no header templating. The conversion also removes the oauth
      # settings. Albedo starts its own sign-in flow when a user asks, so
      # those settings have no effect in the rendered server.
      headers = removeAttrs (server.headers or { }) (lib.optional (token != null) token.name);
    in
    lib.filterAttrs (_: value: value != null && value != [ ] && value != { }) (
      removeAttrs server [
        "oauth"
        "headers"
      ]
      // lib.optionalAttrs (headers != { }) { inherit headers; }
      // lib.optionalAttrs (token != null) { bearerTokenEnvVar = token.variable; }
    );
}
