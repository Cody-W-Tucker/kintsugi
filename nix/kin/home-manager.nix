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
    enable = lib.mkEnableOption "the kin CLI and Kintsugi agent skills";
    skills = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      readOnly = true;
      default = skills;
      description = "Kintsugi's agent skills, by skill directory name.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ packages.${pkgs.stdenv.hostPlatform.system}.kin ];
  };
}
