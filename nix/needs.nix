{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;

  duration = types.strMatching "([0-9]+(ms|[smhdwy]))+";

  given =
    type:
    types.coercedTo (types.functionTo types.raw) (declare: declare { inherit config lib pkgs; }) type;

  for = mkOption {
    type = duration;
    default = "0s";
    description = "How long it must last before it counts, as a Prometheus duration such as \"30m\".";
  };
  summary = mkOption {
    type = types.str;
    description = "What went wrong, in the words the person and the agent are told. It may use Prometheus templates such as `{{ $labels.host }}`.";
  };
  runbook = mkOption {
    type = types.str;
    default = "";
    description = "How the agent should work on this problem: where to look first, and what it must never do.";
  };
  notifyOnly = mkOption {
    type = types.bool;
    default = false;
    description = "Whether to only tell the person, without starting an agent. The message is sent once and closes when the problem is gone.";
  };

  objective = types.submodule {
    options = {
      inherit
        for
        summary
        runbook
        notifyOnly
        ;
      type = mkOption {
        type = types.enum [
          "availability"
          "success"
          "freshness"
          "latency"
          "correctness"
          "durability"
        ];
        description = "The question it answers. availability: does it respond? success: does the job work? freshness: is it recent enough? latency: is it fast enough? correctness: is the result right? durability: can I get it back?";
      };
      indicator = mkOption {
        type = types.attrTag {
          query = mkOption {
            type = types.str;
            description = "PromQL expression whose value is the reading.";
          };
          probe = mkOption {
            type = types.package;
            description = "Program that prints the reading as one number. Printing nothing means there was no activity to measure; failing means it could not tell, which never counts as met.";
          };
        };
        description = "Where the reading comes from: `query` when Prometheus already has the number, `probe` when something has to go and check.";
      };
      interval = mkOption {
        type = types.nullOr duration;
        default = null;
        description = "How often the probe runs, such as \"5m\" or \"30d\". Every probe needs either this or `onChange`; a query takes neither.";
      };
      onChange = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Runs the probe once each time this text changes, instead of at an interval, for a reading that only a known change can move. Use something that names the version of what it reads, such as a hash of a file in the configuration.";
      };
      target = mkOption {
        type = types.attrTag {
          min = mkOption {
            type = types.number;
            description = "The lowest reading that still meets the objective.";
          };
          max = mkOption {
            type = types.number;
            description = "The highest reading that still meets the objective.";
          };
        };
        description = "The threshold the reading must meet: at or above (`min`), or at or below (`max`).";
      };
    };
  };

  alert = types.submodule {
    options = {
      inherit
        for
        summary
        runbook
        notifyOnly
        ;
      expr = mkOption {
        type = types.str;
        description = "PromQL expression that returns a series while the problem exists.";
      };
    };
  };

  checkInterval =
    need: name: objective:
    if objective.indicator ? probe && objective.interval == null && objective.onChange == null then
      throw "Objective `${name}` of need `${need}` has a probe but no `interval` or `onChange`. Say how often it runs, such as \"5m\", or what change it follows."
    else if objective.interval != null && objective.onChange != null then
      throw "Objective `${name}` of need `${need}` sets both `interval` and `onChange`. Keep the one that says when its reading can change."
    else if objective.indicator ? query && objective.onChange != null then
      throw "Objective `${name}` of need `${need}` sets `onChange`, which only a probe uses. Remove it: Prometheus evaluates a query on its own schedule."
    else if objective.indicator ? query && objective.interval != null then
      throw "Objective `${name}` of need `${need}` sets `interval`, which only a probe uses. Remove it: Prometheus evaluates a query on its own schedule."
    else
      objective;
in
{
  key = "github:Cody-W-Tucker/kintsugi#needs";

  options.kintsugi.needs = mkOption {
    description = "What people rely on this system for, and how to tell when it stops being true.";
    default = { };
    type = types.attrsOf (
      types.submodule (
        { name, ... }:
        {
          options = {
            experience = mkOption {
              type = types.str;
              description = "What its user sees, hears or does, in their terms, such as \"Photos taken on a phone appear in the library within a minute.\"";
            };
            partOf = mkOption {
              type = types.nullOr types.str;
              default = null;
              description = "The larger need this one is a part of.";
            };
            servedBy = mkOption {
              type = types.listOf types.str;
              default = [ ];
              description = "What serves it from somewhere `at` does not cover, by option path, such as \"services.example\" or \"environment.systemPackages.ripgrep\"; in a Home Manager configuration, relative to the user.";
            };
            at = mkOption {
              type = types.listOf types.str;
              default = [ ];
              description = "Locations whose declarations serve it: a file such as \"hosts/server.nix\", a directory such as \"modules/web/\", or a label a module was given.";
            };
            objectives = mkOption {
              type = given (types.attrsOf objective);
              default = { };
              apply = lib.mapAttrs (checkInterval name);
              description = "What must stay true for the experience to hold. A set, or a function of `{ config, lib, pkgs, ... }` that returns one.";
            };
            alerts = mkOption {
              type = given (types.attrsOf alert);
              default = { };
              description = "Early warnings, such as a filling disk, that threaten the experience before anyone feels it. A set, or a function of `{ config, lib, pkgs, ... }` that returns one.";
            };
          };
        }
      )
    );
  };
}
