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

  person -->|"declares"| need
  need -->|"declares"| alerts
  need -->|"declares"| query
  need -->|"declares"| probe
  need -->|"explains itself by"| served
  need -->|"nests under"| partof
  alerts -->|"become rules"| rules
  query -->|"become rules"| rules
  probe -->|"run when due, and reach Prometheus through the node exporter as"| rules
  served -->|"explains components to"| coverage
  partof -->|"nests under in the tree"| coverage
```

## Parts

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Need | Experience plus optional alerts, objectives, locations, components, and a parent need | [nix/needs.nix](../../nix/needs.nix) |
| Objectives and alerts | Each names a reading, a target or expression, a summary, and a runbook; `notifyOnly` makes it tell the person instead of starting an agent | [nix/needs.nix](../../nix/needs.nix) |
| Probe indicator | A program run on an interval or when its `onChange` text changes, printing one number, or nothing, or failing | [nix/needs.nix](../../nix/needs.nix), [src/probes/](../../src/probes/) |
| Skill | How an agent declares a need and turns it into monitoring | [skills/kintsugi-needs/](../../skills/kintsugi-needs/) |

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

- **What goes in:** a PromQL reading for a query objective, a program for a probe objective, or a PromQL expression for an alert.
- **What comes out:** Prometheus rules in one group, labelled with the need each one belongs to.
- **Who uses it:** Prometheus evaluates them; the repair checker sends firing problems to an agent, or tells the person when `notifyOnly` is set.
- **What it relies on:** Prometheus enabled where needs declare alerts or objectives, plus how long the condition must last.
- **What you can change:** the target for an objective, the summary and runbook each carries, and `notifyOnly`.
- An objective's target is a minimum or a maximum the reading must meet.
- An alert returns a series while a problem exists, and both carry how long the condition must last.

## Probe indicator

A probe objective runs a program on an interval or when a named text changes, instead of querying Prometheus, so you can watch what Prometheus cannot already see.

- **What goes in:** the program and exactly one of `interval` or `onChange`: it prints one number, or nothing, or fails.
- `onChange` runs the program once for each new text; a query objective takes neither.
- An hourly tick with the text unchanged only compares the recorded hash and stops.
- A failed `onChange` run is tried again at the next tick.
- **What comes out:** a reading Prometheus compares with the target, exactly as for a query objective.
- **What it relies on:** the default module, whose timers run due programs, and an enabled node exporter carrying its reading.
- The Blood runner is dispatched as `kintsugi probe`, while Nix timers still run the shell probe until the final wiring replaces it.
- Printing nothing means no activity: there is no reading, and so no alert.
- Failing, or printing anything but one number, means it could not tell: the last reading is kept.
- If that goes on, a `<objective>-unclear` alert follows with the objective's `notifyOnly` setting, and evaluation refuses that name for another alert or objective.
- An `onChange` probe has no too-old unclear alert, because nothing changing leaves its old reading right.
- A failed or missing `onChange` reading still alerts as unclear.
- **What you can change:** the program, the interval or `onChange` text, and the target, summary, runbook, and `notifyOnly`, as for any objective.
- A workaround's probe is a different program with the same field name, reproducing a breakage without the workaround.
- `kin workarounds --test` runs that other probe, and [Workarounds](workarounds.md) covers it.
