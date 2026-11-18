# T3 Code from an upstream nightly.
#
# nixpkgs packages 0.1.8, which refuses `/compact` for ACP agents: its
# acpRegistry flavor never wired compaction, so the client answers "This
# provider does not support context compaction." before the agent sees the
# prompt. pingdotgg/t3code#28822 fixed that on 2026-11-12 and it ships in the
# nightlies only, so carry one here until nixpkgs has a release with it.
{ pkgs }:
let
  version = "0.1.11-nightly.20261119.4928";
  src = pkgs.fetchFromGitHub {
    owner = "pingdotgg";
    repo = "t3code";
    tag = "v${version}";
    hash = "sha256-pdgf+a/oaaOzlHqk8+GmoD123KaEKCRZmN7ILI4ae6c=";
  };
  nixpkgsT3Code = "${pkgs.path}/pkgs/by-name/t3/t3code";
  # Same build the nixpkgs derivation describes, over a different source: keep
  # every flag, rebuild the two hashes it pins.
  unwrapped = (pkgs.callPackage "${nixpkgsT3Code}/unwrapped.nix" { }).overrideAttrs (old: {
    inherit version src;
    pnpmDeps = pkgs.fetchPnpmDeps {
      pnpm = pkgs.pnpm_12;
      inherit (old) pname pnpmWorkspaces;
      inherit version src;
      fetcherVersion = 5;
      hash = "sha256-s/vm8Ox4o/AYpNC/amYP1KFWwh7SY5bCmVBuIJn9f/c=";
    };
  });
in
pkgs.callPackage "${nixpkgsT3Code}/package.nix" { t3code-unwrapped = unwrapped; }
