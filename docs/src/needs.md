# Needs

A need is declared beside the service that serves it, so the reason travels with the code.
One required sentence, the experience, ties the rest together: alerts and objectives are how that sentence gets watched.

```mermaid
flowchart TB
  person["Person"]
  need["Need: experience is required"]
  alerts["Alerts"]
  query["Query objectives"]
  probe["Probe objectives"]
  served["Served by: locations and named components"]
  partof["Part of: a larger need"]
  rules["Prometheus rules"]
  coverage["Coverage compares hosts with needs"]
  refused["Evaluation refuses the declaration"]

  person -->|"declares"| need
  need -->|"declares"| alerts
  need -->|"declares"| query
  need -->|"declares"| probe
  need -->|"explains itself by"| served
  need -->|"nests under"| partof
  alerts -->|"become rules"| rules
  query -->|"become rules"| rules
  probe -->|"are refused by"| refused
  served -->|"explains components to"| coverage
  partof -->|"nests under in the tree"| coverage
```

## Parts

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Need | Experience plus optional alerts, objectives, locations, components, and a parent need | [nix/needs.nix](../../nix/needs.nix) |
| Objectives and alerts | Each names a reading, a target or expression, a summary, and a runbook | [nix/needs.nix](../../nix/needs.nix) |
| Probe indicator | A program that prints one number, or nothing, or fails | [nix/needs.nix](../../nix/needs.nix) |

## Need

The experience is the only required field, so a need can start as one sentence beside the code it explains.

- **What goes in:** the declaration, in NixOS or in a Home Manager user's configuration.
- **What comes out:** one entry per need, carrying its experience to everything that reads needs.
- **Who uses it:** the default module, which builds rules; `kin`, which builds coverage reports; and workarounds, which can keep a need.
- **What you can change:** every field, beside the code that serves the need.
- `partOf` nests a need under a larger one.
- `at` names files, directories, or labels whose declarations serve it.
- `servedBy` names components from somewhere `at` does not cover, by option path.

## Objectives and alerts

An objective or alert turns the experience into something that can fire, in the person's terms.

- **What goes in:** a PromQL reading for a query objective, or a PromQL expression for an alert.
- **What comes out:** Prometheus rules in one group, labelled with the need each one belongs to.
- **Who uses it:** Prometheus evaluates them; the repair checker sends firing problems to an agent.
- **What it relies on:** Prometheus enabled where needs declare alerts or objectives, plus how long the condition must last.
- **What you can change:** the target for an objective, and the summary and runbook each carries for the agent.
- An objective's target is a minimum or a maximum the reading must meet.
- An alert returns a series while a problem exists, and both carry how long the condition must last.

## Probe indicator

A probe objective is declared but not run, so evaluation fails until a runner exists and you use a query objective instead.

- **What it relies on:** nothing runs a probe objective yet, in NixOS or in Home Manager alike.
- [Repair](repair.md) draws the missing runner as a gap.
- A workaround's probe is a different program with the same field name, reproducing a breakage without the workaround.
- `kin workarounds --test` runs that other probe, and [Workarounds](workarounds.md) covers it.
