# Kintsugi

Systems that mend themselves, and come back better.

NixOS makes sure your software is installed as declared.
Kintsugi covers what happens after that: declare what you rely on a service for and how to tell when it stops, so an agent can be sent to repair it, and temporary workarounds get noticed and removed.

It is named after the craft of mending broken pottery with gold, where the repair stays visible and the bowl is worth more for it.

## Declare a need

Import `nixosModules.needs`, or `homeManagerModules.needs` in Home Manager, and declare each need beside the service that serves it:

```nix
kintsugi.needs.backups = {
  experience = "If I delete something, or a disk dies, last night's copies bring it back.";
  objectives = {
    snapshot-recent = {
      type = "freshness";
      indicator.query = "(time() - max by (host) (restic_backup_timestamp)) / 3600";
      target.max = 30;
      summary = "The server has not backed up lately.";
      runbook = "If the backup needs rerunning after the fix, give me the command.";
    };
  };
};
```

Only `experience` is required, so a need can start as one sentence.

## Import the modules

- `nixosModules.default` adds repair: it generates Prometheus rules from alerts and objectives, watches firing alerts, and sends an agent.
- `nixosModules.needs` declares needs alone; `nixosModules.workarounds` declares dated workarounds alone.
- Home Manager mirrors the last two as `homeManagerModules.needs` and `homeManagerModules.workarounds`; `homeManagerModules.kin` installs `kin` when `programs.kin.enable` is set, and exposes `programs.kin.skills` (also the flake's top-level `skills` output) for your harness to install.

## Read the manual

The [Kintsugi manual](https://cody-w-tucker.github.io/kintsugi/) shows how needs, coverage, workarounds, and repair feed each other, and what is still missing.
