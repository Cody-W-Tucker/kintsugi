A need is declared beside the service that serves it, so the reason travels with the code.
One required sentence, the experience, ties the rest together: alerts and objectives are how that sentence gets watched.

```mermaid
flowchart LR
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
  need --> alerts
  need --> query
  need --> probe
  need --> served
  need --> partof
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

The experience is the only required field, so a need can start as one sentence.
`partOf` nests a need under a larger one.
`at` names files, directories, or labels whose declarations serve it.
`servedBy` names components from somewhere `at` does not cover, by option path.

- **What goes in:** the declaration, in NixOS or in a Home Manager user's configuration.
- **What comes out:** one entry per need, carrying its experience to everything that reads needs.
- **Who uses it:** the default module, which builds rules; `kin`, which builds coverage reports; and workarounds, which can keep a need.
- **What you can change:** every field, beside the code that serves the need.

## Objectives and alerts

An objective says what must stay true, with a type naming the question it answers.
Its target is a minimum or a maximum the reading must meet.
An alert is an early warning that returns a series while a problem exists.
Both carry how long the condition must last, a summary, and a runbook for the agent.

- **What goes in:** a PromQL reading for a query objective, or a PromQL expression for an alert.
- **What comes out:** Prometheus rules in one group, labelled with the need each one belongs to.
- **Who uses it:** Prometheus evaluates them; the repair checker sends firing problems to an agent.
- **What it relies on:** Prometheus enabled where needs declare alerts or objectives.

## Probe indicator

A probe objective is declared but not run.
Evaluation fails while any need has one, in NixOS or in Home Manager alike.
Until a runner exists, use a query objective instead.
[Repair](repair.md) draws the missing runner as a gap.

A workaround's probe is a different program with the same field name.
It reproduces a breakage without the workaround, and `kin workarounds --test` runs it.
[Workarounds](workarounds.md) covers that one.
