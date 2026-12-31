host:
let
  inherit (host) config;
  lib = host.lib or host.pkgs.lib or host._module.args.pkgs.lib;
  attr = lib.concatMapStringsSep "." builtins.toJSON;
  scoped =
    path: scopeName: scope:
    lib.mapAttrsToList (
      name: w:
      let
        report = scope.kintsugi.workaroundReports.${name};
      in
      {
        inherit name;
        scope = scopeName;
        inherit (w) reviewBy keeps obsolete;
        messages = { inherit (report.messages) obsolete due fixed; };
        probe =
          if w.probe == null then
            null
          else
            {
              attr = attr (
                [ "config" ]
                ++ path
                ++ [
                  "kintsugi"
                  "workarounds"
                  name
                  "probe"
                ]
              );
              program = builtins.unsafeDiscardStringContext (
                if w.probe ? meta.mainProgram then
                  lib.getExe w.probe
                else if (w.probe.executable or false) then
                  toString w.probe
                else
                  let
                    attempt = builtins.tryEval (lib.getExe w.probe);
                  in
                  if attempt.success then
                    attempt.value
                  else
                    throw "kintsugi.workarounds.${name}.probe has no meta.mainProgram, so kin workarounds --test cannot tell which program to run; set meta.mainProgram on the probe package, or use pkgs.writeShellScript for a single-file probe."
              );
            };
      }
    ) (scope.kintsugi.workarounds or { });
in
scoped [ ] "NixOS" config
++ lib.concatLists (
  lib.mapAttrsToList (
    user:
    scoped [
      "home-manager"
      "users"
      user
    ] "Home Manager user ${user}"
  ) (config.home-manager.users or { })
)
