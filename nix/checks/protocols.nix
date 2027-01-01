{ pkgs }:
let
  inherit (pkgs) lib;
  stub = name: pkgs.writeShellScript name (builtins.readFile ./protocol-stubs.sh);
  host =
    protocol:
    (import "${pkgs.path}/nixos/lib/eval-config.nix" {
      system = null;
      modules = [
        ../kintsugi.nix
        ({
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
            protocols.package-conflict = protocol;
          };
        })
      ];
    }).config;
  stubs = pkgs.linkFarm "protocol-stubs" (lib.genAttrs [ "systemctl" "journalctl" ] stub);
  scripts = config: {
    escalate = lib.getExe config.services.kintsugi.package;
    sessions = config.systemd.services.kintsugi-repair-sessions.serviceConfig.ExecStart;
    retry = config.systemd.services."kintsugi-package-conflict-retry".serviceConfig.ExecStart;
  };
  facts = {
    need = "updates";
    units = [
      "build"
      "upgrade"
    ];
    updates."inputs@" = "Continue the unfinished branch.";
    repository = "/build/repository";
    instructions = "Fix it carefully.";
  };
  configured = host facts;
  overridden = host (
    facts
    // {
      responses.transient = "repair";
      prompts.fixing = "OWN FIXING RULES";
    }
  );
  without = host null;
in
assert
  configured.systemd.services."kintsugi-package-conflict-retry".serviceConfig.TimeoutStartSec
  == "infinity";
pkgs.runCommandLocal "kintsugi-protocols" {
  nativeBuildInputs = [
    pkgs.git
    pkgs.jq
  ];
  PROGRAM_STUBS = stubs;
  CONFIGURED_ESCALATE = (scripts configured).escalate;
  CONFIGURED_SESSIONS = (scripts configured).sessions;
  REPORT_SCRIPT = configured.systemd.services."kintsugi-package-conflict@".script;
  WITHOUT_ESCALATE = (scripts without).escalate;
  WITHOUT_SESSIONS = (scripts without).sessions;
  OVERRIDDEN_ESCALATE = (scripts overridden).escalate;
  OVERRIDDEN_SESSIONS = (scripts overridden).sessions;
  RETRY_SCRIPT = (scripts configured).retry;
} (builtins.readFile ./protocols.sh)
