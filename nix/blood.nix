{ pkgs }:
let
  inherit (pkgs) lib;
  inherit (pkgs.stdenv.hostPlatform) system;
  releases = {
    x86_64-linux = {
      arch = "x86_64";
      hash = "sha256-Y0cJpd89zqC2kirW1IxCbP6SmH8UV8ShPmeKtJFc8as=";
    };
    aarch64-linux = {
      arch = "arm64";
      hash = "sha256-23VckSod5UFSuhy3vrzAz3JmNWQW308p5lDfO66Wo4c=";
    };
  };
  release =
    releases.${system} or (throw "Kintsugi needs Blood, which has no release for ${system}");
  installCompilerSh = builtins.readFile ./protocols/install-compiler.sh;
in
pkgs.stdenvNoCC.mkDerivation (
  final:
  let
    archive = pkgs.fetchurl {
      url = "https://github.com/anomalyco/blood/releases/download/v${final.version}/blood-${final.version}-linux-${release.arch}.tar.gz";
      inherit (release) hash;
    };
  in
  {
    pname = "blood";
    version = "0.0.30";
    src = archive;
    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    dontUnpack = true;
    dontStrip = true;
    BLOOD_OUT = builtins.placeholder "out";
    BLOOD_ARCHIVE = "${archive}";
    installPhase = installCompilerSh;
    meta.platforms = lib.attrNames releases;
  }
)
