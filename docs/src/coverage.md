Coverage compares what evaluation says a host runs with the needs declared for it.
The judgment is plain: every running component should have a reason, and every reason should still run somewhere.

```mermaid
flowchart LR
  flake["Flake evaluation per host and user"]
  components["Components the source enables or names"]
  needs["Needs with locations and named components"]
  report["kin coverage report to the person"]
  changed["kin coverage changed, against the merge base"]
  tree["kin needs tree, nested by part of"]

  flake -->|"reads"| components
  flake -->|"reads"| needs
  components -->|"matches against"| report
  needs -->|"explains or fails to explain"| report
  changed -->|"lists only what this change adds or breaks"| report
  needs -->|"groups and nests"| tree
```

## Parts

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Component reading | Enabled services, programs, units, timers, containers, and packages from this source | [nix/kin/coverage.nix](../../nix/kin/coverage.nix) |
| kin program | Reports over every NixOS host of the flake and its Home Manager users | [nix/kin/kin.sh](../../nix/kin/kin.sh) |
| Needs tree | Groups needs by name across hosts and nests them by `partOf` | [nix/kin/needs-tree.jq](../../nix/kin/needs-tree.jq) |
| kin wiring | The `kin` package with its reading and rendering helpers | [nix/kin/default.nix](../../nix/kin/default.nix) |

## Components

A component is something a host has because someone outside the project uses it.
Evaluation reads enabled services, programs, and virtualisation options.
It also reads named systemd units and timers, containers, and packages.
Only definitions from this source count; a component defined elsewhere is not read.

- **What goes in:** each host's evaluated configuration, including its Home Manager users.
- **What comes out:** component names with the files that enabled or named them.
- **Who uses it:** the coverage reports and the needs tree.
- **What it relies on:** the flake evaluating; a host that fails to evaluate is reported, not hidden.

## Unexplained and missing

A component is uncovered when no need's `at` covers its location and no `servedBy` names it.
A need has a missing component when its `servedBy` names a tracked component the host no longer has.
A need with nothing serving it, no parent, and no dangling `servedBy` is also listed as missing.
That last case reads as "(no components serve it)".

- **What comes out:** each host's uncovered components and its needs with missing components.
- **Who uses it:** the person, who alone knows why a component is there.
- **What you can change:** the need's `at` or `servedBy`, or delete the need.

## Unwatched needs

A need is unwatched when it has no objective or alert of its own.
Coverage lists those needs with the experience each describes.
A parent need does not watch its parts: the flag follows each need's own declarations.
So a tree of bare experiences reads as a map, not as monitoring.

## Changed only

The changed report compares each host with the merge base of the upstream branch.
It runs only when Nix or lockfile changes exist since that base.
It lists uncovered components this change adds.
It lists needs this change leaves with a missing component.
It does not list unwatched needs, even ones this change adds.
