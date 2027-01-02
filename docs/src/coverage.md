# Coverage

Coverage compares what evaluation says a host runs with the needs declared for it.
The judgment is plain: every running component should have a reason, and every reason should still run somewhere.

```mermaid
flowchart TB
  person["Person reads the report"]
  flake["Flake evaluation per host and user"]
  components["Components the source enables or names"]
  needs["Needs with locations and named components"]
  report["Coverage report to the person"]
  changed["Coverage changed, against the merge base"]
  tree["Needs tree, nested by part of"]
  downstream["Downstream Home Manager configuration"]
  hmkin["Home Manager kin module"]

  person -->|"declares, fixes, or deletes a need"| needs
  flake -->|"reads"| components
  flake -->|"reads"| needs
  components -->|"matches against"| report
  needs -->|"explains or fails to explain"| report
  changed -->|"lists only what this change adds or breaks"| report
  needs -->|"groups and nests"| tree
  report -->|"shows uncovered components and missing needs to"| person
  tree -->|"shows each need's parts to"| person
  flake -->|"supplies kin and skills by name to"| hmkin
  downstream -->|"enables kin in"| hmkin
  hmkin -->|"names skill directories for wiring into"| downstream
  hmkin -->|"when enabled, installs kin for"| person
```

## Parts

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Component reading | Enabled services, programs, units, timers, containers, and packages from this source | [nix/kin/coverage.nix](../../nix/kin/coverage.nix) |
| kin program | Blood reports over every NixOS host of the flake and its Home Manager users, dispatched as `kintsugi kin` | [src/kin/](../../src/kin/) |
| Needs tree | Groups needs by name across hosts and nests them by `partOf`; Blood renders it | [src/kin/needs.blood](../../src/kin/needs.blood) |
| kin wiring | A thin wrapper over the Blood binary, passing the coverage and workarounds Nix readers and git | [nix/kin/default.nix](../../nix/kin/default.nix) |
| kin in Home Manager | `programs.kin.enable` installs `kin` for a Home Manager user; read-only `programs.kin.skills` names each skill directory, enabled or not | [nix/kin/home-manager.nix](../../nix/kin/home-manager.nix), [flake.nix](../../flake.nix) |
| Skill | How an agent traces a component to its purpose in the reports | [skills/kintsugi-coverage/](../../skills/kintsugi-coverage/) |

## Components

A component is something a host has because someone outside the project uses it, listed with the files that enabled or named it.

- **What goes in:** each host's evaluated configuration, including its Home Manager users.
- **What comes out:** enabled services, programs, and virtualisation options, plus named systemd units and timers, containers, and packages.
- **Who uses it:** the coverage reports and the needs tree.
- **What it relies on:** the flake evaluating, with definitions from this source only.
- A host that fails to evaluate is reported, not hidden.

## Unexplained and missing

Only you know why a component is there, so the person reading the report decides what each listing means.

- **What goes in:** component locations, and each need's `at` and `servedBy`.
- **What comes out:** uncovered components it cannot explain, and needs whose named components the host no longer has.
- A need with nothing serving it, no parent, and no dangling `servedBy` is also listed as missing.
- That last case reads as "(no components serve it)".
- **Who uses it:** the person, who declares, fixes, or deletes the need.
- **What you can change:** the need's `at` or `servedBy`, or delete the need.

## Unwatched needs

Unwatched needs are the reasons nothing watches anymore, listed with the experience each describes.

- **What comes out:** needs with no objective or alert of their own, even where a parent need has one.
- A parent need does not watch its parts: the flag follows each need's own declarations.
- So a tree of bare experiences reads as a map, not as monitoring.

## Changed only

The changed report narrows the judgment to what this change adds or breaks, against the merge base.

- **What goes in:** each host compared with the merge base, only when Nix or lockfile changes exist since that base.
- **What comes out:** uncovered components this change adds, and needs this change leaves with a missing component.
- It does not list unwatched needs, even ones this change adds.
- A failing or unreadable base cache does not stop the comparison: the base is re-evaluated uncached and the report still appears.
- **Who uses it:** the person, asked about listed items in a change review only if the project wires `coverage --changed` into its pipeline.

## kin in Home Manager

A Home Manager user downstream gets `kin` from `programs.kin.enable`, without a path into this flake's packages.

- **What comes out:** when enabled, the `kin` package in that user's packages.
- **Who uses it:** a downstream harness configuration, which reads the read-only `programs.kin.skills` and installs those directories itself.
- **What you can change:** whether `kin` is enabled.
- Enabling `kin` does not install the skills; the skills option is there whether or not it is enabled.
- Downstream wiring outside Home Manager uses the flake's top-level `skills` output, which names each directory under `skills/` the same way.
