# The write-for-humans skill, fetched from Tangled and laid out as the skill
# directory. Upstream is a git repo with SKILL.md at the root plus references/
# and scripts/ beside it, so the package copies those three into the output.
# The skill is prose guidance for agents. It needs no build and puts nothing on
# PATH: agents read it from ~/.agents/skills/write-for-humans/ like any other
# skill.
{
  lib,
  stdenvNoCC,
  fetchgit,
}:

stdenvNoCC.mkDerivation {
  pname = "write-for-humans-skill";
  version = "0.1.0";

  src = fetchgit {
    url = "https://tangled.sh/apex.atproto.ceo/write-for-humans-skill.git";
    rev = "3711750cf3976abc6f9edbf906d31bd653ac0013";
    hash = "sha256-LXYzwkxHyAj4eDlDNAod+MQVQntle9p0UmgtdyvuquQ=";
  };

  installPhase = ''
    runHook preInstall

    mkdir -p $out/references $out/scripts
    cp SKILL.md $out/
    cp references/document-types.md references/editing-guide.md $out/references/
    cp scripts/style_check.py scripts/test_style_check.py $out/scripts/
    chmod -R u-w $out

    runHook postInstall
  '';

  meta = {
    description = "Write-for-humans prose skill, fetched from Tangled and built as an Agent Skill";
    homepage = "https://tangled.org/apex.atproto.ceo/write-for-humans-skill";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
  };
}
