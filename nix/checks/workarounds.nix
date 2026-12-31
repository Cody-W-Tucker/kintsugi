{ pkgs }:
let
  inherit (pkgs) lib;
  entry = {
    reason = "r";
    upstream = "u";
    breaks = "it breaks";
    undo = "delete the pin in demo.nix";
  };
  reproduce = exit: pkgs.writeShellScript "reproduce-${toString exit}" "exit ${toString exit}";
  evaluated = lib.evalModules {
    modules = [
      ../workarounds.nix
      { options.warnings = lib.mkOption { type = lib.types.listOf lib.types.str; }; }
      { _module.args = { inherit pkgs; }; }
      {
        _file = "/nix/store/00000000000000000000000000000000-source/modules/demo.nix";
        kintsugi.needs.photos.experience = "Photos taken on a phone appear in the library";
        kintsugi = {
          today = "20261205093000";
          workarounds = {
            due = entry // {
              reviewBy = "2026-12-05";
              files = [ "scripts/demo.py" ];
            };
            pending = entry // {
              reviewBy = "2026-12-06";
              probe = reproduce 0;
              keeps = "nobody-declared-this";
            };
            gone = entry // {
              reviewBy = "2027-01-01";
              obsolete = true;
              keeps = "photos";
            };
          };
        };
      }
    ];
  };
  inherit (evaluated.config) warnings;
  says = needle: lib.any (lib.hasInfix needle) warnings;
  reviewedOn =
    reviewBy:
    (builtins.tryEval
      (lib.evalModules {
        modules = [
          ../workarounds.nix
          { options.warnings = lib.mkOption { type = lib.types.listOf lib.types.str; }; }
          {
            kintsugi.workarounds.pin = entry // {
              inherit reviewBy;
            };
          }
        ];
      }).config.kintsugi.workarounds.pin.reviewBy
    ).success;
  listed = import ../kin/workarounds.nix {
    inherit lib;
    inherit (evaluated) config;
  };
in
assert lib.assertMsg (
  builtins.length warnings == 3
) "kintsugi.workarounds warned ${builtins.toJSON warnings}";
assert lib.assertMsg (
  says "Workaround `due` (modules/demo.nix, scripts/demo.py) passed its review date 2026-12-05"
  && says "is no longer needed"
  && says "Remove it: delete the pin in demo.nix."
  && says "Without it: it breaks."
  && says "drive the need `photos` (Photos taken on a phone appear in the library.) to record that its user still has it"
  && says "keeps the need `nobody-declared-this`, which no `kintsugi.needs` entry declares"
  && says "drive the scenario that broke"
) "kintsugi.workarounds warned ${builtins.toJSON warnings}";
assert reviewedOn "2027-01-01" && reviewedOn "2028-02-29" && reviewedOn "2000-02-29";
assert
  !(lib.any reviewedOn [
    "TBD"
    "2027-13-01"
    "2027-02-30"
    "2027-02-29"
    "1900-02-29"
  ]);
assert lib.assertMsg
  (
    let
      probes = builtins.filter (w: w.probe != null) listed;
    in
    (map (w: w.name) probes) == [ "pending" ]
    && (builtins.head probes).probe.program == toString (reproduce 0)
    && (builtins.head probes).probe.attr
    == "\"config\".\"kintsugi\".\"workarounds\".\"pending\".\"probe\""
  )
  "kin workarounds listed ${builtins.toJSON listed}";
pkgs.runCommandLocal "kintsugi-workarounds" { } "touch $out"
