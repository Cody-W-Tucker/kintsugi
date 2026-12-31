# Kintsugi

Systems that mend themselves, and come back better.

NixOS makes sure your software is installed as declared. Kintsugi is for what happens after that: you declare what you rely on a service for and how to tell when it stops, so that an agent can be sent to repair it.

It is named after the craft of mending broken pottery with gold, where the repair stays visible and the bowl is worth more for it.

## Declare a need

Import `nixosModules.needs`, or `homeManagerModules.needs` in Home Manager, and declare each need beside the service that serves it:

```nix
kintsugi.needs.backups = {
  experience = "If I delete something, or a disk or database dies, last night's copies bring it back.";

  objectives = { pkgs, ... }: {
    snapshot-recent = {
      type = "freshness";
      indicator.query = "(time() - max by (host) (restic_backup_timestamp)) / 3600";
      target.max = 30;
      summary = "The server has not backed up lately.";
      runbook = "If the backup needs rerunning after the fix, give me the command.";
    };
    restore-works = {
      type = "durability";
      indicator.probe = pkgs.writeShellApplication {
        name = "restore-works";
        text = builtins.readFile ./restore-works.sh;
      };
      interval = "30d";
      target.min = 100;
      summary = "A test restore from the backup failed.";
      runbook = "Find which files or database did not come back. Never prune snapshots.";
    };
  };

  alerts.disk-full = {
    expr = "node_filesystem_avail_bytes / node_filesystem_size_bytes * 100 < 10";
    for = "10m";
    summary = "The {{ $labels.host }} backup disk is almost full.";
    runbook = "Find what is growing and stop it at the source.";
  };
};
```

- An **objective** says what good looks like: a reading and the target it must meet.
- An **alert** catches trouble before anyone feels it, such as a filling disk.
- A **probe** prints its reading as one number. Printing nothing means there was no activity to measure, and failing means it could not tell, which never counts as met.

Only `experience` is required, so a need can start as one sentence. [nix/needs.nix](nix/needs.nix) describes every field.

## Coverage

`nix run .#kin -- coverage` compares what runs on each NixOS host with the needs that explain it, and lists each host's uncovered components — the things no need explains — any need naming a component the host no longer has, and the unwatched needs, which have no objective or alert of their own, shown with the experience each describes. `coverage --changed` lists only what this change adds or breaks since the merge base; it does not list unwatched needs. `needs` prints every host's needs as a tree, with the components serving each one. These are reports and always exit 0; `kin --help` gives the details.

## Workarounds

Import `nixosModules.workarounds`, or `homeManagerModules.workarounds` in Home Manager, set `kintsugi.today` to the flake's `self.lastModifiedDate` (again inside each Home Manager user's configuration, where the NixOS setting does not reach), and declare each temporary workaround as a `kintsugi.workarounds.<name>` entry beside the code it changes. Builds warn once an entry is obsolete or past its `reviewBy` date, with the steps to remove it. `nix run .#kin -- workarounds` lists every host's entries by review date against today's date, with removal steps for each that is due or no longer needed; `--test` also runs each entry's probe. [nix/workarounds.nix](nix/workarounds.nix) describes every field, and [docs/decisions.md](docs/decisions.md) gives why builds and `kin` use different dates.

## Repair

Import `nixosModules.default` to import the needs module and add `services.kintsugi`. It generates Prometheus rules from every alert and query objective, watches the firing alerts, starts an agent with the need's experience, reading, query and runbook, and brings the person's answer back to the same session.

```nix
services.kintsugi = {
  enable = true;
  user = "repair";
  prometheus.url = "http://127.0.0.1:9090";
  agent.command = "/run/current-system/sw/bin/repair-agent";
  agent.directory = "/var/lib/repair";
  notify.command = "/run/current-system/sw/bin/notify";
};
```

`notify.command` implements the same `ask`, `done`, `asked` and `post` verbs as a message board; the option description has the full contract. `services.prometheus.enable` must be on where needs declare alerts or objectives, and `services.kintsugi.package` exposes the `escalate <need> <summary> <runbook>` command for direct reports.

`services.kintsugi.workarounds.enable` adds a nightly check that runs `kin workarounds --test --json` on the latest commit of the remote's default branch in `workarounds.configuration` (default `agent.directory`), and gives an agent the entries that are past their review date, no longer needed, or whose test could not tell. `workarounds.instructions` says when the agent may merge a removal itself.

Recovery depends on Prometheus scraping `node_load1` with a `host` label about every minute from the machine; without that series, a recovered problem is never cleared. Alert and objective results should carry a `host` label; a result without one is treated as belonging to this machine.

## Status

Early. Alerts and query objectives are watched and repaired by the default module, with reminders, three tries, a ten-minute steady recovery and the monitoring-down problem. The option description of `services.kintsugi.notify.command` documents the notification contract.

Still to come:

- Running probes. An objective with `indicator.probe` is part of the schema, but the default module fails evaluation on one until probes run.
- "Tried before" history, `kin status` and `kin seams`.
