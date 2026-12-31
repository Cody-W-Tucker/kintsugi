{ pkgs }:
pkgs.writeShellApplication {
  name = "kin";
  runtimeInputs = [
    pkgs.coreutils
    pkgs.gawk
    pkgs.git
    pkgs.gnugrep
    pkgs.gnused
    pkgs.jq
  ];
  runtimeEnv = {
    KIN_COVERAGE_NIX = "${./coverage.nix}";
    KIN_NEEDS_TREE = "${./needs-tree.jq}";
    KIN_WORKAROUNDS_LIST = "${./workarounds.jq}";
    KIN_WORKAROUNDS_NIX = "${./workarounds.nix}";
  };
  text = builtins.readFile ./kin.sh;
  meta.description = "Compare what runs on each machine with what people rely on it for";
}
