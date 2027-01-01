---
name: kintsugi-needs
description: Use when adding or changing a service in a configuration using Kintsugi, describing what someone relies on, or turning a need into a Prometheus alert, query objective or scheduled probe.
---

# Declare what should keep working

Read nearby `kintsugi.needs` and look for an existing experience to extend. Ask what the person needs to be able to do if the code leaves that unclear. Put the declaration beside the service. For declarations alone import `nixosModules.needs` or `homeManagerModules.needs` from Kintsugi.

Start with `experience` alone if the signal or acceptable threshold is unknown. For example, if the backup timestamp is in Unix seconds and the person accepts a 30-hour gap:

```nix
kintsugi.needs.backups = {
  experience = "I can recover yesterday's files after losing a disk.";
  objectives.snapshot-recent = {
    type = "freshness";
    indicator.query = "(time() - max by (host) (restic_backup_timestamp)) / 3600";
    target.max = 30;
    summary = "The last backup is over 30 hours old.";
    runbook = "Check the backup timer and last job log. Ask before restoring files.";
  };
};
```

Check the metric, units and host labels against real data. A missing series can produce no alert. This example measures age; restoring files needs separate evidence.

- For a reading choose `availability`, `success`, `freshness`, `latency`, `correctness` or `durability`. Set exactly one inclusive bound, `target.min` or `target.max`.
- Use `indicator.query` without `interval` for existing metrics. Otherwise supply an executable package as `indicator.probe` and set `interval` on the objective, e.g. `"5m"`. Verify it as the configured service user. Print one number for a reading, nothing for no activity, and fail if measurement is impossible. Failure retains the previous reading and sustained failure alerts as `<name>-unclear`. Reserve that name.
- For a condition returning a series only while broken, use `alerts.<name>.expr`. Both forms require `summary`. Set `for` to tolerate brief failures, `runbook` for repair guidance and `notifyOnly = true` when the person wants a message without an agent.

Use unique need names across the machine and its users. Within each need keep alert and objective names distinct and matching `[a-z0-9][a-z0-9-]*`. For automatic monitoring check the host imports `nixosModules.default`, configures and enables `services.kintsugi` and enables Prometheus. Probes also require the node exporter. Use `kintsugi-coverage` to check which components the declaration explains.
