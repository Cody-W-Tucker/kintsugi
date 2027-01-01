---
name: kintsugi-coverage
description: Use when reviewing a Kintsugi configuration change for coverage, finding why a component runs, tracing a need across hosts, or investigating missing components or unwatched needs in kin reports.
---

# Trace a component to its purpose

From the configuration flake root, where host evaluation is allowed, use Kintsugi's `kin` package. These reports evaluate NixOS hosts and their Home Manager users. Read the output even on exit 0. List any unreadable hosts as unknown.

- `kin needs` maps experiences to components by host. `kin needs backups` narrows it to one need and its parts.
- `kin coverage --changed` compares with the upstream merge base for `.nix` or `flake.lock` changes. It reports newly uncovered components and missing components left by the change.
- `kin coverage` includes existing gaps and unwatched needs. Use it whenever checking monitoring, even after a clean change report.

For each finding, inspect the named host, user and source location:

1. **Uncovered:** ask which experience the component serves if unclear. Use `kintsugi-needs` for a new experience. For an existing one, set `at = [ "modules/backups.nix" ];` for a whole file, or use a directory or module label only if everything there serves that need. For a single component elsewhere use its reported path, e.g. `servedBy = [ "environment.systemPackages.ripgrep" ];`. In Home Manager omit the `home-manager.users.<user>.` prefix.
2. **Missing:** check for renames, host conditions and removals. Correct stale paths. For `(no components serve it)` find what implements the experience now. Confirm the need has ended before deleting it.
3. **Unwatched:** check the need's own objectives and alerts. `partOf` groups needs in an acyclic tree; children inherit no monitoring. Agree on a meaningful signal before adding a watch.

Repeat the relevant report and inspect the affected subtree. Identify remaining gaps by host and distinguish intentional unwatched experiences from unresolved questions.
