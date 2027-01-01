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
assert lib.assertMsg (
  let
    probes = builtins.filter (w: w.probe != null) listed;
  in
  (map (w: w.name) probes) == [ "pending" ]
  && (builtins.head probes).probe.program == toString (reproduce 0)
  &&
    (builtins.head probes).probe.attr == "\"config\".\"kintsugi\".\"workarounds\".\"pending\".\"probe\""
) "kin workarounds listed ${builtins.toJSON listed}";
pkgs.runCommandLocal "kintsugi-workarounds" { nativeBuildInputs = [ pkgs.jq ]; } ''
  cat >filter-fixture.json <<'EOF'
  [{"name":"goneAll","scope":"NixOS","host":"h1","reviewBy":"2026-12-01","keeps":[],"obsolete":true,"messages":{"obsolete":"Remove goneAll.","due":"Review goneAll.","fixed":"Remove goneAll fixed."},"probe":null},
   {"name":"kept","scope":"NixOS","host":"h1","reviewBy":"2026-12-01","keeps":[],"obsolete":true,"messages":{"obsolete":"Remove kept.","due":"Review kept.","fixed":"Remove kept fixed."},"probe":null},
   {"name":"dueKept","scope":"NixOS","host":"h1","reviewBy":"2026-01-01","keeps":[],"obsolete":true,"messages":{"obsolete":"Remove dueKept.","due":"Review dueKept.","fixed":"Remove dueKept fixed."},"probe":null},
   {"name":"keptUnclear","scope":"NixOS","host":"h1","reviewBy":"2026-12-01","keeps":[],"obsolete":true,"messages":{"obsolete":"Remove keptUnclear.","due":"Review keptUnclear.","fixed":"Remove keptUnclear fixed."},"probe":null},
   {"name":"unclearOnly","scope":"NixOS","host":"h1","reviewBy":"2026-12-01","keeps":[],"obsolete":false,"messages":{"obsolete":"Remove unclearOnly.","due":"Review unclearOnly.","fixed":"Remove unclearOnly fixed."},"probe":{"attr":"a-unclearOnly","program":"p-unclearOnly"}},
   {"name":"fixedAll","scope":"NixOS","host":"h1","reviewBy":"2026-12-01","keeps":[],"obsolete":false,"messages":{"obsolete":"Remove fixedAll.","due":"Review fixedAll.","fixed":"Remove fixedAll fixed."},"probe":{"attr":"a-fixed","program":"p-fixed"}}]
  [{"name":"goneAll","scope":"NixOS","host":"h2","reviewBy":"2026-12-01","keeps":[],"obsolete":true,"messages":{"obsolete":"Remove goneAll.","due":"Review goneAll.","fixed":"Remove goneAll fixed."},"probe":null},
   {"name":"kept","scope":"NixOS","host":"h2","reviewBy":"2026-12-01","keeps":[],"obsolete":false,"messages":{"obsolete":"Remove kept.","due":"Review kept.","fixed":"Remove kept fixed."},"probe":null},
   {"name":"dueKept","scope":"NixOS","host":"h2","reviewBy":"2026-01-01","keeps":[],"obsolete":false,"messages":{"obsolete":"Remove dueKept.","due":"Review dueKept.","fixed":"Remove dueKept fixed."},"probe":null},
   {"name":"keptUnclear","scope":"NixOS","host":"h2","reviewBy":"2026-12-01","keeps":[],"obsolete":false,"messages":{"obsolete":"Remove keptUnclear.","due":"Review keptUnclear.","fixed":"Remove keptUnclear fixed."},"probe":{"attr":"a-keptUnclear","program":"p-keptUnclear"}}]
  EOF
  jq -rs --arg today 2026-06-15 --argjson fixed '[["fixedAll","h1","a-fixed","p-fixed"]]' --argjson tested true --argjson unclear '[{"name":"unclearOnly","scope":"NixOS","text":"unclearOnly: its test failed with status 2 before it could tell"},{"name":"keptUnclear","scope":"NixOS","text":"keptUnclear: its test failed with status 2 before it could tell"}]' --argjson json true -f ${../kin/workarounds.jq} filter-fixture.json >filtered.json
  jq -e '(map(.name) | sort) == ["dueKept", "fixedAll", "goneAll", "keptUnclear", "unclearOnly"]' filtered.json >/dev/null
  jq -e '([.[] | select(.name == "keptUnclear") | .act] | .[0][0] | contains("Keep its code while any host needs it")) and ([.[] | select(.name == "keptUnclear") | .act] | .[0][1] | contains("its test failed with status 2"))' filtered.json >/dev/null
  jq -e '([.[] | select(.name == "goneAll") | .act] | .[0] == ["Remove goneAll."])' filtered.json >/dev/null
  jq -e '([.[] | select(.name == "fixedAll") | .act] | .[0] == ["Remove fixedAll fixed."])' filtered.json >/dev/null
  jq -e '([.[] | select(.name == "unclearOnly") | .act] | .[0] == ["unclearOnly: its test failed with status 2 before it could tell"])' filtered.json >/dev/null
  jq -e '([.[] | select(.name == "dueKept") | .act] | .[0][0] | contains("Keep its code while any host needs it")) and ([.[] | select(.name == "dueKept") | .act] | .[0][0] | contains("Review dueKept."))' filtered.json >/dev/null
  touch $out
''
