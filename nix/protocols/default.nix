{ pkgs }:
let
  blood = import ../blood.nix { inherit pkgs; };
  buildSh = builtins.readFile ./build.sh;

  protocol =
    name: src:
    pkgs.stdenvNoCC.mkDerivation {
      name = "kintsugi-${name}";
      inherit src;
      nativeBuildInputs = [
        blood
        pkgs.clang
        pkgs.makeWrapper
      ];
      BLOOD_CPU = "generic";
      PROTOCOL_OUT = builtins.placeholder "out";
      PROTOCOL_NAME = "kintsugi-${name}";
      buildPhase = buildSh;
      dontInstall = true;
      meta = {
        description = "Kintsugi's ${name} protocol";
        mainProgram = "kintsugi-${name}";
        inherit (blood.meta) platforms;
      };
    };
in
{
  package-conflict = protocol "package-conflict" ./package-conflict;
}
