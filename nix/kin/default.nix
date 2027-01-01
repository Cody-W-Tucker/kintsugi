{
  pkgs,
  kintsugi ? import ../kintsugi-bin.nix { inherit pkgs; },
}:
let
  inherit (pkgs) lib;
in
pkgs.writeShellApplication {
  name = "kin";
  runtimeInputs = [ pkgs.git ];
  runtimeEnv = {
    KIN_COVERAGE_NIX = "${./coverage.nix}";
    KIN_WORKAROUNDS_NIX = "${./workarounds.nix}";
  };
  text = ''
    exec ${lib.getExe kintsugi} kin "$@"
  '';
  meta = {
    description = "Compare what runs on each machine with what people rely on it for";
    mainProgram = "kin";
  };
}
