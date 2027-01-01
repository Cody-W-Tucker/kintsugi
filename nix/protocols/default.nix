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
    releases.${system} or (throw "Kintsugi protocols need Blood, which has no release for ${system}");

  blood = pkgs.stdenvNoCC.mkDerivation (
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
      installPhase = builtins.readFile ./install-compiler.sh;
    }
  );

  protocol =
    name: src:
    let
      plumbing = builtins.concatStringsSep "\n" [
        blood.version
        release.hash
        (builtins.readFile ./build.sh)
        (builtins.readFile ./install-compiler.sh)
        (builtins.readFile ./default.nix)
        (builtins.readFile ../kintsugi.nix)
        (builtins.readFile ../escalate/common.sh)
        (builtins.readFile ../escalate/escalate.sh)
        (builtins.readFile ../escalate/repair-sessions.sh)
      ];
      version = builtins.substring 0 12 (
        builtins.hashString "sha256" (
          builtins.unsafeDiscardStringContext "${plumbing} ${builtins.path { path = src; }}"
        )
      );
    in
    pkgs.stdenvNoCC.mkDerivation {
      pname = "kintsugi-${name}";
      inherit version src;
      nativeBuildInputs = [
        blood
        pkgs.clang
        pkgs.makeWrapper
      ];
      BLOOD_CPU = "generic";
      PROTOCOL_OUT = builtins.placeholder "out";
      PROTOCOL_NAME = "kintsugi-${name}";
      PROTOCOL_VERSION = version;
      buildPhase = builtins.readFile ./build.sh;
      dontInstall = true;
      meta = {
        description = "Kintsugi's ${name} protocol";
        mainProgram = "kintsugi-${name}";
        platforms = lib.attrNames releases;
      };
    };
in
{
  package-conflict = protocol "package-conflict" ./package-conflict;
}
