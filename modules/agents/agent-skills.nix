# Builds the skills that every agent shares as a single directory.
# skills.nix links that directory into home-manager homes. The image
# configuration links the same directory into image homes.
{ pkgs, self' }:
# Puts each skill in its own subdirectory because symlinkJoin merges the
# directories in its paths. A SKILL.md file at the root would hide every
# other skill.
pkgs.symlinkJoin {
  name = "agent-skills";
  paths = [
    ./skills
    # Uses the built modern-web-guidance package from pkgs/modern-web-guidance
    # instead of a vendored copy. The package contains the guides and the
    # command-line program that its SKILL.md uses.
    (pkgs.linkFarm "modern-web-guidance-skill" [
      {
        name = "modern-web-guidance";
        path = self'.packages.modern-web-guidance;
      }
    ])
  ];
}
