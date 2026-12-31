A workaround is declared beside the code it changes, with why it breaks and how to undo it.
From that one entry, builds warn, `kin` lists, probes test, and a nightly agent removes what ran out.

```mermaid
flowchart LR
  entry["Workaround entry beside the code"]
  build["Build warnings at the declared date"]
  kin["kin workarounds, against today"]
  probe["Workaround probe, when tested"]
  act["Removal steps, or keep on hosts still needing it"]
  nightly["Nightly check on the latest remote commit"]
  session["Agent repair session"]
  person["Person judges what an agent cannot test"]

  entry -->|"warns once obsolete or past review"| build
  entry -->|"is listed by review date"| kin
  probe -->|"reports still breaking or fixed to"| kin
  kin -->|"gives removal steps for entries to act on"| act
  nightly -->|"runs the listing with tests, in a fresh clone"| kin
  act -->|"hands new entries to"| session
  session -->|"asks before merging when only a person can judge"| person
```

## Parts

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Workaround entries | Builds warn on obsolete, due, or undeclared-need entries | [nix/workarounds.nix](../../nix/workarounds.nix) |
| Per-host reading | Each host's and user's entries, messages, and probe programs | [nix/kin/workarounds.nix](../../nix/kin/workarounds.nix) |
| Listing | Groups entries by name and scope across hosts, soonest review first | [nix/kin/workarounds.jq](../../nix/kin/workarounds.jq) |
| Skill | How an agent declares, tests, and removes a workaround | [skills/kintsugi-workarounds/](../../skills/kintsugi-workarounds/) |

## Declaring

Each entry records its reason, its upstream tracker, and a concrete review date.
It also records what breaks without it and the exact undo edit.
Optional fields name the other files changed and the need the workaround keeps.
An entry that keeps an undeclared need warns until the need exists.

- **What goes in:** the entry, in the same module as the workaround itself.
- **What comes out:** removal steps naming the files, the breakage, and the need to drive afterwards.
- **Who uses it:** builds, `kin`, and the nightly agent.
- **What it relies on:** a declared date to review against, set from the flake's last commit.

## Two dates, on purpose

Builds warn against the configuration's declared date.
One commit therefore always warns the same way.
`kin workarounds` uses today's real date instead.
A quiet repository cannot hide an overdue entry from `kin`.
[Decisions](../../docs/decisions.md) records this separation as chosen.

## Testing with a probe

A workaround's probe reproduces the breakage without the workaround.
Exit zero means it still breaks; exit one means upstream fixed it.
Anything else, or a probe that will not build, means the test could not tell.
Probes run only through `kin workarounds --test`, never as a flake check.
That keeps an upstream fix from failing unrelated changes.

This probe differs from a probe objective's probe.
The objective kind is refused at evaluation; [Needs](needs.md) covers it.
The workaround kind runs on demand and at night.

## Nightly removal

The nightly check fetches the remote's latest default-branch commit.
It runs the tested listing inside a fresh clone of that commit.
Entries already in a live repair session are not handed out again.
The rest go to one agent, one at a time, following the [skill](../../skills/kintsugi-workarounds/SKILL.md).
The agent may merge a removal itself only when it tested that the kept need still holds.
When only the person can judge, it opens the change and asks first.
