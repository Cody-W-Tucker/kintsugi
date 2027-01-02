{
  packages,
  skills,
}:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.kin;
in
{
  options.programs.kin = {
    enable = lib.mkEnableOption "the kin CLI";
    skills = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      readOnly = true;
      default = skills;
      description = "Kintsugi's agent skills, by skill directory name, for your harness configuration to install.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ packages.${pkgs.stdenv.hostPlatform.system}.kin ];
  };
}
