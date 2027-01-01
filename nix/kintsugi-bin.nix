{
  pkgs,
  blood ? import ./blood.nix { inherit pkgs; },
}:
let
  inherit (pkgs) lib;
  buildSh = builtins.readFile ./build-blood.sh;
  src = lib.fileset.toSource {
    root = ./..;
    fileset = lib.fileset.unions [
      ../package.blood
      ../blood-lint.json
      ../src
    ];
  };
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "kintsugi";
  version = "0.1.0";
  inherit src;
  nativeBuildInputs = [
    blood
    pkgs.clang
  ];
  BLOOD_CPU = "generic";
  KINTSUGI_OUT = builtins.placeholder "out";
  buildPhase = buildSh;
  dontInstall = true;
  meta = {
    description = "Kintsugi CLI and runtime";
    mainProgram = "kintsugi";
    inherit (blood.meta) platforms;
  };
}
