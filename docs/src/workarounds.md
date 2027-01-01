# Workarounds

A workaround is declared beside the code it changes, with why it breaks and how to undo it.
From that one entry, builds warn, `kin` lists and tests, and an optional scheduled check hands what ran out to an agent.

```mermaid
flowchart TB
  entry["Workaround entry beside the code"]
  build["Build warnings at the declared date"]
  kin["kin workarounds, against today"]
  probe["Workaround probe, when tested"]
  check["Scheduled check, when enabled"]
  agent["Agent in a repair session"]
  act["Removal, new review date, fixed test, or question to the person"]
  person["Person updating the system"]

  entry -->|"warns once obsolete or past review"| build
  entry -->|"is listed by review date"| kin
  probe -->|"reports still breaking or fixed to"| kin
  check -->|"runs kin workarounds --test --json on the newest commit"| kin
  kin -->|"gives removal steps for entries to act on"| act
  check -->|"gives the whole new list to one"| agent
  agent -->|"confirms, removes, fixes the test, or asks"| act
  person -->|"follows the removal steps when updating, or answers the agent"| act
```

## Parts

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Workaround entries | Builds warn on obsolete, due, or undeclared-need entries | [nix/workarounds.nix](../../nix/workarounds.nix) |
| Per-host reading | Each host's and user's entries, messages, and probe programs | [nix/kin/workarounds.nix](../../nix/kin/workarounds.nix) |
| Listing | Groups entries by name and scope across hosts, soonest review first | [nix/kin/workarounds.jq](../../nix/kin/workarounds.jq) |
| Scheduled check | When enabled, weekly by default, on the newest commit of `agent.directory`; one agent gets the whole new list | [nix/kintsugi.nix](../../nix/kintsugi.nix), [nix/escalate/workarounds.sh](../../nix/escalate/workarounds.sh) |
| Skill | How an agent declares, tests, and removes a workaround | [skills/kintsugi-workarounds/](../../skills/kintsugi-workarounds/) |

## Declaring

Each entry carries its own removal instructions, so whoever acts on it needs no separate runbook.

- **What goes in:** the entry, in the same module as the workaround itself.
- **What comes out:** removal steps naming the files, the breakage, and the need to drive afterwards.
- **Who uses it:** builds, `kin workarounds`, and the scheduled check through it.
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
- **Who uses it:** `kin workarounds --test` and the scheduled check's `--json` run, never as a flake check.
- In `--json`, an unclear test reaches the agent even when another host still needs the workaround.
- Keeping probes out of flake checks keeps an upstream fix from failing unrelated changes.
- This probe differs from a probe objective's probe, which runs on a timer and feeds Prometheus.
- [Needs](needs.md) covers that one; the workaround kind runs through `kin workarounds --test`.

## Removal after an update

Updating is what makes a workaround unnecessary, so whoever updates can remove it then, and an enabled check hands the same list to an agent after that update.

- **What goes in:** the build warnings and `kin workarounds` listing from that update, or the scheduled check's filtered list.
- **What comes out:** the workaround removed, a new review date, a fixed test, or a question to the person.
- **Who uses it:** whoever updates the system, and, when enabled, one agent given the whole list at once.
- One agent gets the whole list because entries often share a file, and separate agents would collide.
- **What it relies on:** the check fetches the newest commit of the default branch of the checkout in `agent.directory`, leaving its checked-out files untouched.
- **What you can change:** whether the check runs, when it runs (weekly by default), and what the agent is told about workarounds.
- The agent confirms the breakage is gone before removing, merges a confirmed removal whose checks pass, and asks when only the person can judge.
- `--json` leaves out a workaround another host still needs, unless it is past its review date or its test could not tell.
- The plain listing still shows such a workaround, with its keep-the-code note.
- An entry is not given again while the session holding it exists, so an unfinished removal comes back by itself.
- If any host's entries cannot be read, `--json` exits nonzero and no agent is given anything.
- Whoever updates follows the [skill](../../skills/kintsugi-workarounds/SKILL.md) when an agent does the removal.
- [Decisions](../../docs/decisions.md) records why the check is weekly after the update, not nightly.
