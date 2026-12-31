# Workarounds

A workaround is declared beside the code it changes, with why it breaks and how to undo it.
From that one entry, builds warn, `kin` lists, and probes test; whoever updates the system removes what ran out then.

```mermaid
flowchart TB
  entry["Workaround entry beside the code"]
  build["Build warnings at the declared date"]
  kin["kin workarounds, against today"]
  probe["Workaround probe, when tested"]
  act["Removal steps, or keep on hosts still needing it"]
  person["Person updating the system"]

  entry -->|"warns once obsolete or past review"| build
  entry -->|"is listed by review date"| kin
  probe -->|"reports still breaking or fixed to"| kin
  kin -->|"gives removal steps for entries to act on"| act
  person -->|"follows the removal steps when updating"| act
```

## Parts

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Workaround entries | Builds warn on obsolete, due, or undeclared-need entries | [nix/workarounds.nix](../../nix/workarounds.nix) |
| Per-host reading | Each host's and user's entries, messages, and probe programs | [nix/kin/workarounds.nix](../../nix/kin/workarounds.nix) |
| Listing | Groups entries by name and scope across hosts, soonest review first | [nix/kin/workarounds.jq](../../nix/kin/workarounds.jq) |
| Skill | How an agent declares, tests, and removes a workaround | [skills/kintsugi-workarounds/](../../skills/kintsugi-workarounds/) |

## Declaring

Each entry carries its own removal instructions, so whoever acts on it needs no separate runbook.

- **What goes in:** the entry, in the same module as the workaround itself.
- **What comes out:** removal steps naming the files, the breakage, and the need to drive afterwards.
- **Who uses it:** builds and `kin workarounds`.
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
- **Who uses it:** `kin workarounds --test` only, never as a flake check.
- Keeping probes out of flake checks keeps an upstream fix from failing unrelated changes.
- This probe differs from a probe objective's probe, which runs on a timer and feeds Prometheus.
- [Needs](needs.md) covers that one; the workaround kind runs only through `kin workarounds --test`.

## Removal when updating

Nothing checks workarounds on a schedule, so updating the system is what prompts a removal.

- **What goes in:** the build warnings and `kin workarounds` listing from that update, with removal steps for what ran out.
- **What comes out:** the workaround removed, or a new review date with what was learned recorded as its reason.
- **Who uses it:** whoever updates the system, following the [skill](../../skills/kintsugi-workarounds/SKILL.md) when an agent does the removal.
- [Decisions](../../docs/decisions.md) records why no scheduled check remains.
