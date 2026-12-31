source: host:
let
  inherit (host) config options;
  lib = host.lib or host.pkgs.lib or host._module.args.pkgs.lib;
  prefix = source + "/";
  ours = file: !(lib.hasPrefix "/nix/store/" file) || lib.hasPrefix prefix file;
  where = file: lib.removePrefix prefix file;
  attempt =
    value: fallback:
    let
      result = builtins.tryEval value;
    in
    if result.success then result.value else fallback;

  toKeySet =
    items:
    builtins.listToAttrs (
      map (name: {
        inherit name;
        value = true;
      }) items
    );

  unwrap =
    value:
    if lib.isAttrs value && value ? _type then
      if value._type == "if" then
        lib.optionals (attempt value.condition false) (unwrap value.content)
      else if value._type == "merge" then
        lib.concatMap unwrap value.contents
      else if value._type == "override" || value._type == "order" then
        unwrap value.content
      else
        [ ]
    else
      [ value ];

  definitions = option: attempt (option.definitionsWithLocations or [ ]) [ ];
  mine = option: builtins.filter (d: ours (toString d.file)) (definitions option);
  values =
    option:
    lib.concatMap (
      d:
      map (value: {
        inherit value;
        at = where (toString d.file);
      }) (unwrap d.value)
    ) (mine option);

  enabled =
    path: opts: cfg:
    lib.concatLists (
      lib.mapAttrsToList (
        name: option:
        let
          switch = attempt (
            lib.isAttrs option && !(lib.isOption option) && option ? enable && lib.isOption option.enable
          ) false;
          set = if switch then mine option.enable else [ ];
        in
        lib.optional (set != [ ] && attempt (cfg.${name}.enable or false) false == true) {
          component = "${path}.${name}";
          at = map (d: where (toString d.file)) set;
        }
      ) (attempt opts { })
    );

  named =
    path: option:
    let
      foreign = toKeySet (
        lib.concatMap (
          d: lib.concatMap (v: if lib.isAttrs v then lib.attrNames v else [ ]) (unwrap d.value)
        ) (builtins.filter (d: !ours (toString d.file)) (definitions option))
      );
      own = builtins.filter (d: lib.isAttrs d.value) (values option);
    in
    lib.concatMap (
      d:
      map (name: {
        component = "${path}.${name}";
        at = [ d.at ];
      }) (builtins.filter (name: !(foreign ? ${name})) (lib.attrNames d.value))
    ) own;

  packages =
    path: option:
    lib.concatMap (
      d:
      lib.optionals (lib.isList d.value) (
        map (package: {
          component = "${path}.${attempt (lib.getName package) "unknown"}";
          at = [ d.at ];
        }) d.value
      )
    ) (values option);

  merged =
    entries:
    lib.mapAttrsToList (component: found: {
      inherit component;
      at = lib.unique (lib.concatMap (e: e.at) found);
    }) (lib.groupBy (e: e.component) entries);

  systemdNix = attempt (options.systemd-nix.valueMeta.configuration.options or { }) { };

  hostComponents = merged (
    builtins.concatLists [
      (enabled "services" options.services config.services)
      (enabled "programs" options.programs config.programs)
      (enabled "virtualisation" options.virtualisation config.virtualisation)
      (named "systemd.services" options.systemd.services)
      (named "systemd.timers" options.systemd.timers)
      (named "systemd.user.services" options.systemd.user.services)
      (named "systemd.user.timers" options.systemd.user.timers)
      (named "systemd-nix.units" (systemdNix.units or { }))
      (named "systemd-nix.user.units" (systemdNix.user.units or { }))
      (named "virtualisation.oci-containers.containers" (
        options.virtualisation.oci-containers.containers or { }
      ))
      (packages "environment.systemPackages" options.environment.systemPackages)
    ]
  );

  users = attempt (options.home-manager.users.valueMeta.attrs or { }) { };

  userComponents = lib.concatLists (
    lib.mapAttrsToList (
      user: meta:
      let
        inherit (meta.configuration) config options;
        path = "home-manager.users.${user}";
      in
      merged (
        builtins.concatLists [
          (enabled "${path}.services" options.services config.services)
          (enabled "${path}.programs" options.programs config.programs)
          (named "${path}.systemd.user.services" options.systemd.user.services)
          (named "${path}.systemd.user.timers" options.systemd.user.timers)
          (packages "${path}.home.packages" options.home.packages)
        ]
      )
    ) users
  );

  declared =
    path: needs:
    lib.mapAttrsToList (name: need: {
      inherit name;
      inherit (need) experience;
      partOf = need.partOf or null;
      at = need.at or [ ];
      servedBy = map (s: if path == "" then s else "${path}.${s}") need.servedBy;
      watched = (need.objectives or { }) != { } || (need.alerts or { }) != { };
    }) needs;

  covers = prefix: at: at == prefix || lib.hasPrefix "${lib.removeSuffix "/" prefix}/" at;

  servedHere = need: component: lib.any (at: lib.any (prefix: covers prefix at) need.at) component.at;

  needs =
    declared "" (config.kintsugi.needs or { })
    ++ lib.concatLists (
      lib.mapAttrsToList (
        user: meta: declared "home-manager.users.${user}" (meta.configuration.config.kintsugi.needs or { })
      ) users
    );

  components = hostComponents ++ userComponents;
  names = map (c: c.component) components;
  nameSet = toKeySet names;
  servedBy =
    need:
    lib.unique (need.servedBy ++ map (c: c.component) (builtins.filter (servedHere need) components));
  served = lib.concatMap servedBy needs;
  servedSet = toKeySet served;
  parentNames = lib.unique (lib.concatMap (n: if n.partOf == null then [ ] else [ n.partOf ]) needs);
  parentSet = toKeySet parentNames;
  tracked =
    name:
    let
      own = lib.removePrefix "home-manager.users." name;
      path =
        if own == name then name else lib.concatStringsSep "." (builtins.tail (lib.splitString "." own));
    in
    lib.any (kind: lib.hasPrefix "${kind}." path) [
      "services"
      "programs"
      "virtualisation"
      "systemd"
      "systemd-nix"
      "environment.systemPackages"
      "home.packages"
    ];
  exists = name: attempt (lib.hasAttrByPath (lib.splitString "." name) config) false;
  dangling = n: builtins.filter (s: !(nameSet ? ${s}) && (tracked s || !(exists s))) n.servedBy;
  empty = builtins.filter (
    n: (servedBy n) == [ ] && !(parentSet ? ${n.name}) && dangling n == [ ]
  ) needs;
in
{
  components = builtins.length components;
  inherit names;
  needs = map (n: {
    inherit (n)
      name
      experience
      partOf
      watched
      ;
    components = builtins.filter (c: nameSet ? ${c}) (servedBy n);
  }) needs;
  uncovered = builtins.filter (c: !(servedSet ? ${c.component})) components;
  missing =
    lib.concatMap (
      n:
      map (component: {
        need = n.name;
        inherit component;
      }) (dangling n)
    ) needs
    ++ map (n: {
      need = n.name;
      component = "(no components serve it)";
    }) empty;
}
