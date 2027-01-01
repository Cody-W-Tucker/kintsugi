# Workarounds

A workaround is declared beside the code it changes, with why it breaks and how to undo it.
From that one entry, builds warn and `kin` lists and tests, and a changed `flake.lock` makes a probe objective count what to act on.

```mermaid
flowchart TB
  entry["Workaround entry beside the code"]
  build["Build warnings at the declared date"]
  kin["kin workarounds, against today"]
  probe["Workaround probe, when tested"]
  lock["Changed flake.lock<br/>a system starts running with"]
  objective["Probe objective<br/>counts workarounds to act on"]
  prometheus["Prometheus alert"]
  checker["Alert checker"]
  agent["Agent in a repair session"]
  act["Removal, new review date, fixed test, or question to the person"]
  person["Person updating the system"]

  entry -->|"warns once obsolete or past review"| build
  entry -->|"is listed by review date"| kin
  probe -->|"reports still breaking or fixed to"| kin
  lock -->|"runs the objective once, on the newest commit"| objective
  objective -->|"publishes its count, and alerts above zero in"| prometheus
  prometheus -->|"fires the alert to"| checker
  checker -->|"hands the one problem to"| agent
  kin -->|"gives removal steps for entries to act on"| act
  agent -->|"confirms, removes, fixes the test, or asks"| act
  person -->|"follows the removal steps when updating, or answers the agent"| act
```

## Parts

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Workaround entries | Builds warn on obsolete, due, or undeclared-need entries | [nix/workarounds.nix](../../nix/workarounds.nix) |
| Per-host reading | Each host's and user's entries, messages, and probe programs | [nix/kin/workarounds.nix](../../nix/kin/workarounds.nix) |
| Listing | Groups entries by name and scope across hosts, soonest review first; Blood lists and tests beside the shell program until the final wiring | [src/kin/workarounds.blood](../../src/kin/workarounds.blood), [nix/kin/workarounds.jq](../../nix/kin/workarounds.jq) |
| Workarounds objective | When `flake.lock` changes, counts entries to act on from the newest commit of `agent.directory`; above zero it alerts like any objective | [nix/kintsugi.nix](../../nix/kintsugi.nix), [nix/escalate/workarounds.sh](../../nix/escalate/workarounds.sh), [src/probes/](../../src/probes/) |
| Skill | How an agent declares, tests, and removes a workaround | [skills/kintsugi-workarounds/](../../skills/kintsugi-workarounds/) |

## Declaring

Each entry carries its own removal instructions, so whoever acts on it needs no separate runbook.

- **What goes in:** the entry, in the same module as the workaround itself.
- **What comes out:** removal steps naming the files, the breakage, and the need to drive afterwards.
- **Who uses it:** builds, `kin workarounds`, and the workarounds objective through its `--json` run.
- **What it relies on:** a declared date to review against, set from the flake's last commit.
- Each entry records its reason, its upstream tracker, and a concrete review date.
- It also records what breaks without it, the exact undo edit, and optionally the other files changed.
- Optional fields also name the need the workaround keeps, and an entry keeping an undeclared need warns until the need exists.

## Two dates, on purpose

Builds warn against the configuration's declared date, while `kin` judges against today, so a quiet repository cannot hide an overdue entry.

- One commit therefore always warns the same way at build time.
- `kin workarounds` uses today's real date instead.
- [Decisions](../../docs/decisions.md) records this separation as chosen.

## Testing with a probe

A workaround's probe tells you whether upstream fixed the breakage, without failing unrelated changes.

- **What goes in:** a program that reproduces the breakage without the workaround.
- **What comes out:** exit zero means it still breaks, and exit one means upstream fixed it.
- Anything else, or a probe that will not build, means the test could not tell.
- **Who uses it:** `kin workarounds --test` and the workarounds objective's `--json` run, never as a flake check.
- In `--json`, an unclear test reaches the agent even when another host still needs the workaround.
- Keeping probes out of flake checks keeps an upstream fix from failing unrelated changes.
- This probe differs from a probe objective's probe, which runs on an interval or a change and feeds Prometheus.
- [Needs](needs.md) covers that one; the workaround kind runs through `kin workarounds --test`.

## Removal after an update

Updating is what makes a workaround unnecessary, so whoever updates can remove it then.
When a system starts running with a different `flake.lock`, the objective runs its probe once and alerts like any other problem.

- **What goes in:** the build warnings and `kin workarounds` listing from that update, or the objective's filtered list after the lock file changed.
- **What comes out:** the workaround removed, a new review date, a fixed test, or a question to the person.
- **Who uses it:** whoever updates the system, and the agent the checker hands the alert to.
- The timer still ticks hourly, but with an unchanged lock file it only compares the recorded hash and stops.
- A failed probe run is tried again at the next tick, instead of waiting for another update.
- **What it relies on:** the probe fetches the newest commit of the default branch of the checkout in `agent.directory`, leaving its checked-out files untouched.
- The Blood counter is `kintsugi workarounds-probe`, using `KIN_COMMAND` or `kin`; Nix still runs the shell counter until the final wiring.
- **What you can change:** whether `workarounds.flake` is set.
- With `workarounds.flake` unset, no objective runs, and updating the system stays the only prompt to remove one.
- The agent confirms the breakage is gone before removing, merges a confirmed removal whose checks pass, and asks when only the person can judge.
- `--json` leaves out a workaround another host still needs, unless it is past its review date or its test could not tell.
- The plain listing still shows such a workaround, with its keep-the-code note.
- An entry past its review date is noticed at the next update, because only an update can make it unnecessary.
- After a removal merges, rerunning the probe command clears the alert on the newest commit.
- If any host's entries cannot be read, `--json` exits nonzero, the probe fails, and nobody can tell whether the objective is met.
- Whoever updates follows the [skill](../../skills/kintsugi-workarounds/SKILL.md) when an agent does the removal.
- [Decisions](../../docs/decisions.md) records why a changed lock file, not the clock, runs the check.
