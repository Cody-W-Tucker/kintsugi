{
  config,
  lib,
  options,
  ...
}:
let
  day = date: builtins.replaceStrings [ "-" ] [ "" ] (builtins.substring 0 10 date);
  due = today: reviewBy: builtins.substring 0 8 (day today) >= day reviewBy;
  sentence = text: if builtins.match ".*[.!?]" text == null then "${text}." else text;
  joined = builtins.concatStringsSep ", ";
  div4 = "(0[048]|1[26]|2[048]|3[26]|4[048]|5[26]|6[048]|7[26]|8[048]|9[26])";
  div4Nonzero = "(0[48]|1[26]|2[048]|3[26]|4[048]|5[26]|6[048]|7[26]|8[048]|9[26])";
  reviewByPattern = "([0-9]{4}-((0[13578]|1[02])-(0[1-9]|[12][0-9]|3[01])|(0[469]|11)-(0[1-9]|[12][0-9]|30)|02-(0[1-9]|1[0-9]|2[0-8]))|([0-9]{2}${div4Nonzero}|${div4}00)-02-29)";

  repoPath =
    file:
    let
      inRepo = builtins.match "/nix/store/[^/]*-source/(.*)" (toString file);
    in
    if inRepo == null then toString file else builtins.head inRepo;

  orderedUnique =
    list:
    let
      indexed = builtins.genList (i: {
        index = i;
        file = builtins.elemAt list i;
      }) (builtins.length list);
      first = builtins.zipAttrsWith (_: builtins.head) (
        map (entry: { ${entry.file} = entry.index; }) indexed
      );
    in
    map (entry: entry.file) (builtins.filter (entry: entry.index == first.${entry.file}) indexed);

  sites =
    {
      files ? [ ],
      ...
    }:
    declaredIn: orderedUnique (declaredIn ++ map repoPath files);

  messages =
    needs: name: w: where:
    let
      kept = w.keeps or null;
      need = needs.${kept} or null;
      drive =
        if kept == null then
          "drive the scenario that broke to record that it no longer does"
        else
          "drive the need `${kept}`${
            if need == null then "" else " (${sentence need.experience})"
          } to record that its user still has it";
      head = "Workaround `${name}`" + (if where == [ ] then "" else " (${joined where})");
      broke = if (w.breaks or null) == null then "" else " Without it: ${sentence w.breaks}";
      context = "${broke} Reason: ${sentence w.reason} Upstream: ${w.upstream}";
      undo =
        if (w.undo or null) == null then
          "revert the change it makes in ${if where == [ ] then "its files" else joined where}"
        else
          w.undo;
      steps = "${sentence undo} Then delete its `${name}` entry and ${drive}.";
    in
    {
      obsolete = "${head} is no longer needed: its obsolete check is true. Remove it: ${steps}${context}";
      due = "${head} passed its review date ${w.reviewBy}. Check upstream. If it is fixed, remove it: ${steps} If not, set a new reviewBy and add what you learned to its reason.${context}";
      fixed = "${head} no longer reproduces its breakage, so upstream fixed it. Remove it: ${steps}${context}";
      undeclared = "${head} keeps the need `${kept}`, which no `kintsugi.needs` entry declares. Declare it beside the code that serves it, with the experience its user relies on, or name the need it does keep.";
    };

  review =
    name: w:
    let
      say = reports.${name}.messages;
    in
    (
      if w.obsolete or false then
        [ say.obsolete ]
      else if due config.kintsugi.today w.reviewBy then
        [ say.due ]
      else
        [ ]
    )
    ++ (if w.keeps != null && !(config.kintsugi.needs ? ${w.keeps}) then [ say.undeclared ] else [ ]);

  entryOptions =
    let
      inherit (lib) mkOption types;
    in
    {
      today = mkOption {
        type = types.strMatching "[0-9]{4}-?[0-9]{2}-?[0-9]{2}.*";
        description = "The date workarounds are reviewed against. Set it to the flake's own `self.lastModifiedDate`, so one commit always gives the same warnings.";
      };
      workarounds = mkOption {
        description = "Temporary workarounds. Each warns, with everything needed to remove it, once it is obsolete or past its review date.";
        default = { };
        type = types.attrsOf (
          types.submodule {
            options = {
              reason = mkOption {
                type = types.str;
                description = "What is broken upstream, and the binding or option the workaround sits on.";
              };
              upstream = mkOption {
                type = types.str;
                description = "The issue, pull request or commit that tracks the upstream fix.";
              };
              reviewBy = mkOption {
                type = types.strMatching reviewByPattern;
                description = "A concrete date; from then on every build warns until the workaround is removed or reviewed again.";
              };
              breaks = mkOption {
                type = types.nullOr types.str;
                default = null;
                description = "What a person or a consumer sees go wrong without the workaround, in their terms. It is what the probe reproduces and what the removal steps drive: the need it `keeps`, or the scenario that broke when it keeps none.";
              };
              undo = mkOption {
                type = types.nullOr types.str;
                default = null;
                description = "The exact edit that removes the workaround once it is no longer needed, naming what to delete or restore in which file. Every warning about the workaround repeats it.";
              };
              files = mkOption {
                type = types.listOf (types.either types.path types.str);
                default = [ ];
                description = "Files the workaround changes besides the one that declares the entry, such as a script or a source file in another language; repository paths or Nix paths.";
              };
              keeps = mkOption {
                type = types.nullOr types.str;
                default = null;
                description = "The `kintsugi.needs` entry this workaround keeps met. Its removal steps drive that need's experience instead of a scenario nobody named.";
              };
              probe = mkOption {
                type = types.nullOr types.package;
                default = null;
                description = "A program that reproduces `breaks` without the workaround: it exits 0 while it still breaks and 1 once it no longer does. `kin workarounds --test` runs it.";
              };
              obsolete = mkOption {
                type = types.bool;
                default = false;
                description = "True once the workaround is no longer needed, observed from what its consumer actually uses; for a package replacement, from the replaced package, not the replacement.";
              };
            };
          }
        );
      };
    };

  locations = builtins.zipAttrsWith (_: lib.concatLists) (
    map (def: builtins.mapAttrs (_: _: [ (repoPath def.file) ]) def.value) (
      builtins.filter (
        def: lib.isAttrs def.value && !(def.value ? _type)
      ) options.kintsugi.workarounds.definitionsWithLocations
    )
  );
  reports = lib.mapAttrs (
    name: w:
    let
      where = sites w (locations.${name} or [ ]);
    in
    {
      files = where;
      messages = messages config.kintsugi.needs name w where;
    }
  ) config.kintsugi.workarounds;
in
{
  imports = [ ./needs.nix ];

  options.kintsugi = entryOptions // {
    workaroundReports = lib.mkOption {
      type = lib.types.raw;
      internal = true;
      readOnly = true;
      description = "For each workaround, the files it touches and what to say once it is obsolete, due or fixed upstream, for `kin workarounds`.";
    };
  };

  config.kintsugi.workaroundReports = reports;

  config.warnings = lib.concatLists (lib.mapAttrsToList review config.kintsugi.workarounds);
}
