{ pkgs }:
let
  inherit (pkgs) lib;
  source = "/nix/store/00000000000000000000000000000000-source";
  host = import "${pkgs.path}/nixos/lib/eval-config.nix" {
    inherit (pkgs.stdenv.hostPlatform) system;
    modules = [
      ../needs.nix
      {
        _file = "/nix/store/11111111111111111111111111111111-source/modules/upstream.nix";
        services.timesyncd.enable = true;
        systemd.services = lib.mkIf true {
          upstream-unit.script = "true";
        };
      }
      {
        _file = "/nix/store/11111111111111111111111111111111-source/systemd-nix.nix";
        options.systemd-nix = lib.mkOption {
          type = lib.types.submoduleWith {
            modules = [
              {
                options = {
                  units = lib.mkOption {
                    type = lib.types.attrsOf (lib.types.attrsOf (lib.types.attrsOf lib.types.raw));
                    default = { };
                  };
                  user.units = lib.mkOption {
                    type = lib.types.attrsOf (lib.types.attrsOf (lib.types.attrsOf lib.types.raw));
                    default = { };
                  };
                };
              }
            ];
          };
          default = { };
        };
      }
      {
        _file = "${source}/hosts/demo.nix";
        boot.loader.grub.enable = false;
        fileSystems."/" = {
          device = "/dev/null";
          fsType = "ext4";
        };
        system.stateVersion = "26.05";
        services.openssh.enable = true;
        services.timesyncd.enable = true;
        environment.systemPackages = [ pkgs.hello ];
        systemd.services.backup.script = "true";
        systemd.services.upstream-unit.serviceConfig.Nice = 5;
        systemd-nix.units."api.service" = {
          Unit.Description = "demo API";
          Service.ExecStart = "true";
        };
        systemd-nix.user.units."api-user.service" = {
          Unit.Description = "demo user API";
          Service.ExecStart = "true";
        };
        kintsugi.needs.remote-shell = {
          experience = "An admin opens a shell on the host from a laptop.";
          servedBy = [
            "services.openssh"
            "services.gone"
            "users.users.root"
            "users.users.gone"
          ];
          objectives.reachable = {
            type = "availability";
            summary = "The host stops answering ssh.";
            indicator.query = "up{job=\"ssh\"}";
            target.min = 1;
          };
        };
        kintsugi.needs.watched-shell = {
          experience = "An operator is warned before the disks fill.";
          servedBy = [ "services.openssh" ];
          alerts.full-disk = {
            summary = "A disk is filling.";
            expr = "true";
          };
        };
      }
      {
        _file = "nixos@backups";
        services.postgresql.enable = lib.mkIf true true;
      }
      {
        _file = "nixos@web/server/{host=demo}";
        services.nginx.enable = true;
        kintsugi.needs.web = {
          experience = "A browser reaches the site by name.";
          at = [ "nixos@web" ];
          partOf = "remote-shell";
        };
      }
    ];
  };
  result = import ../kin/coverage.nix source host;
  servedOf = name: (lib.findFirst (n: n.name == name) { components = null; } result.needs).components;
  watchedOf = name: (lib.findFirst (n: n.name == name) { watched = null; } result.needs).watched;
  uncovered = map (c: c.component) result.uncovered;
in
assert lib.assertMsg (
  uncovered == [
    "environment.systemPackages.hello"
    "services.postgresql"
    "services.timesyncd"
    "systemd-nix.units.api.service"
    "systemd-nix.user.units.api-user.service"
    "systemd.services.backup"
  ]
) "components no need explains: ${builtins.toJSON result.uncovered}";
assert lib.assertMsg (result.components == 8) "components counted: ${toString result.components}";
assert lib.assertMsg (
  result.missing == [
    {
      need = "remote-shell";
      component = "services.gone";
    }
    {
      need = "remote-shell";
      component = "users.users.gone";
    }
  ]
) "servedBy naming an untracked component is missing: ${builtins.toJSON result.missing}";
assert lib.assertMsg
  (servedOf "web" == [ "services.nginx" ] && servedOf "remote-shell" == [ "services.openssh" ])
  "a need covers the components declared at its locations and below them: ${builtins.toJSON result.needs}";
assert lib.assertMsg (
  watchedOf "remote-shell" && watchedOf "watched-shell" && !(watchedOf "web")
) "watched counts only a need's own objectives or alerts: ${builtins.toJSON result.needs}";
pkgs.runCommandLocal "kin-coverage" { nativeBuildInputs = [ pkgs.jq ]; } ''
  jq -rs --arg top "" -f ${../kin/needs-tree.jq} ${./needs-tree.json} >tree
  diff -u ${./needs-tree.txt} tree
  jq -rs --arg top site -f ${../kin/needs-tree.jq} ${./needs-tree.json} >part
  tail -n 4 ${./needs-tree.txt} | diff -u - part
  touch $out
''
