host:
let
  inherit (host) config;
  lib = host.lib or host.pkgs.lib or host._module.args.pkgs.lib;
  attr = lib.concatMapStringsSep "." builtins.toJSON;
  scoped =
    path: scope:
    lib.mapAttrsToList (
      name: w:
      let
        report = scope.kintsugi.workaroundReports.${name};
      in
      {
        inherit name;
        inherit (w) reviewBy keeps obsolete;
        inherit (report) files;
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
                if w.probe ? meta.mainProgram then lib.getExe w.probe else toString w.probe
              );
            };
      }
    ) (scope.kintsugi.workarounds or { });
in
scoped [ ] config
++ lib.concatLists (
  lib.mapAttrsToList (
    user:
    scoped [
      "home-manager"
      "users"
      user
    ]
  ) (config.home-manager.users or { })
)
