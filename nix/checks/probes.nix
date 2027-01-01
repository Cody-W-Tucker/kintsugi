{ pkgs }:
let
  inherit (pkgs) lib;
  flake = lock: pkgs.writeTextDir "flake.lock" lock;
  host =
    lock:
    (import "${pkgs.path}/nixos/lib/eval-config.nix" {
      system = null;
      modules = [
        ../kintsugi.nix
        {
          nixpkgs.pkgs = pkgs;
          system.stateVersion = "26.11";
          services.prometheus = {
            enable = true;
            exporters.node.enable = true;
          };
          services.kintsugi = {
            enable = true;
            user = "repair";
            agent = {
              command = "agent";
              directory = "/build/checkout";
            };
            notify.command = "notify";
            workarounds.flake = flake lock;
          };
        }
      ];
    }).config;
  probe =
    config:
    lib.findFirst (lib.hasPrefix "kintsugi-probe-workarounds") (throw "no workarounds probe") (
      lib.attrNames config.systemd.services
    );
  command =
    config:
    lib.removeSuffix " --if-due" config.systemd.services.${probe config}.serviceConfig.ExecStart;
  rules =
    config:
    (builtins.fromJSON (builtins.unsafeDiscardStringContext (lib.concatStrings config.services.prometheus.rules))).groups;
  ruleNamed =
    config: name:
    lib.findFirst (rule: rule.alert == name) (throw "no ${name} rule") (
      lib.concatMap (group: group.rules) (rules config)
    );
  before = host "before";
  unclear = ruleNamed before "none-to-act-on-unclear";
in
assert unclear.labels.need == "workarounds";
assert lib.hasInfix "kintsugi_probe_success{" unclear.expr && lib.hasInfix "} == 0" unclear.expr;
assert lib.hasInfix "absent(kintsugi_probe_last_run_seconds{" unclear.expr;
assert !(lib.hasInfix "time() -" unclear.expr);
pkgs.runCommandLocal "kintsugi-probes" {
  nativeBuildInputs = [
    pkgs.git
    pkgs.util-linux
  ];
  BEFORE = command before;
  AFTER = command (host "after");
  KIN_STUB = pkgs.writeShellScript "kin" ''
    echo run >>"$RUNS"
    [ "$*" = "workarounds --test --json" ] || exit 2
    cat found.json
    [ ! -e unreadable ]
  '';
} (builtins.readFile ./probes.sh)
