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
            systemd.services = {
              build.script = "true";
              upgrade.script = "true";
              "inputs@".script = "true";
            };
            services.kintsugi = {
              enable = true;
              user = "repair";
              agent = {
                command = "${stub "agent"}";
                diagnose = "${stub "diagnose"}";
              };
              notify.command = "${stub "notify"}";
              instructions = "HOST INSTRUCTIONS";
              protocols.package-conflict = {
                approved = if approve then config.services.kintsugi.protocols.package-conflict.version else "older";
                need = "updates";
                units = [
                  "build"
                  "upgrade"
                ];
                updates."inputs@" = "Continue the unfinished branch.";
                repository = "/build/repository";
                instructions = "Fix it carefully.";
              };
            };
          }
        )
      ];
    }).config;
  stubs = pkgs.linkFarm "protocol-stubs" (lib.genAttrs [ "systemctl" "journalctl" ] stub);
  scripts = config: {
    escalate = lib.getExe config.services.kintsugi.package;
    sessions = config.systemd.services.kintsugi-repair-sessions.serviceConfig.ExecStart;
    retry = config.systemd.services."kintsugi-package-conflict-retry".serviceConfig.ExecStart;
  };
  approved = host true;
  outdated = host false;
in
assert !(lib.any (lib.hasInfix "package-conflict protocol") approved.warnings);
assert lib.any (lib.hasInfix "package-conflict protocol") outdated.warnings;
assert
  approved.systemd.services."kintsugi-package-conflict-retry".serviceConfig.TimeoutStartSec
  == "infinity";
pkgs.runCommandLocal "kintsugi-protocols" {
  nativeBuildInputs = [
    pkgs.git
    pkgs.jq
  ];
  PROGRAM_STUBS = stubs;
  APPROVED_ESCALATE = (scripts approved).escalate;
  APPROVED_SESSIONS = (scripts approved).sessions;
  REPORT_SCRIPT = approved.systemd.services."kintsugi-package-conflict@".script;
  OUTDATED_ESCALATE = (scripts outdated).escalate;
  OUTDATED_SESSIONS = (scripts outdated).sessions;
  RETRY_SCRIPT = (scripts approved).retry;
} (builtins.readFile ./protocols.sh)
