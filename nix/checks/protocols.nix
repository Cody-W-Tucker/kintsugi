{ pkgs }:
let
  inherit (pkgs) lib;
  stub = name: pkgs.writeShellScript name (builtins.readFile ./protocol-stubs.sh);
  host =
    approve:
    (import "${pkgs.path}/nixos/lib/eval-config.nix" {
      system = null;
      modules = [
        ../kintsugi.nix
        (
          { config, ... }:
          {
            nixpkgs.pkgs = pkgs;
            system.stateVersion = "26.11";
            kintsugi.needs.updates.experience = "Updates arrive by themselves";
            services.kintsugi = {
              enable = true;
              user = "repair";
              agent.command = "${stub "agent"}";
              notify.command = "${stub "notify"}";
              instructions = "HOST INSTRUCTIONS";
              protocols.package-conflict = {
                approved = if approve then config.services.kintsugi.protocols.package-conflict.version else "older";
                diagnose = "${stub "diagnose"}";
                evidence = "${stub "evidence"}";
                status = "${stub "status"}";
                head = "${stub "head"}";
                contains = "${stub "contains"}";
                retry = "${stub "retry"}";
              };
            };
          }
        )
      ];
    }).config;
  scripts = config: {
    escalate = lib.getExe config.services.kintsugi.package;
    sessions = config.systemd.services.kintsugi-repair-sessions.serviceConfig.ExecStart;
  };
  approved = host true;
  outdated = host false;
in
assert !(lib.any (lib.hasInfix "package-conflict protocol") approved.warnings);
assert lib.any (lib.hasInfix "package-conflict protocol") outdated.warnings;
pkgs.runCommandLocal "kintsugi-protocols" {
  nativeBuildInputs = [ pkgs.jq ];
  APPROVED_ESCALATE = (scripts approved).escalate;
  APPROVED_SESSIONS = (scripts approved).sessions;
  OUTDATED_ESCALATE = (scripts outdated).escalate;
  OUTDATED_SESSIONS = (scripts outdated).sessions;
} (builtins.readFile ./protocols.sh)
