# Repair

A firing alert becomes a message to an agent in that problem's own session, or, when alert-only, one message to the person and no agent.
Each session carries one problem's tries, reminders, and recovery, from first firing to fixed.

```mermaid
flowchart TB
  prom["Prometheus firing alerts"]
  checker["Alert checker, on a timer"]
  queue["Repair sessions, one problem each"]
  agent["Agent command"]
  board["Message board via notify program"]
  person["Person answers or dismisses"]
  summary["Summary posted to repairs channel"]
  escalate["escalate, for direct reports"]
  protocol["Package-conflict protocol, set by the host"]
  units["Listed build, upgrade and update units"]
  retry["Retry service, starting the listed units in order"]
  recovery["Recovery: alert gone, host reporting steadily"]
  probeObj["Probe objective declared in a need"]
  probeRun["Probe runner, on its own timer"]
  exporter["Node exporter textfile collector"]
  g2["GAP: no record of each repair's cause, fix, and whether it held"]:::gap

  prom -->|"hands firing problems to"| checker
  checker -->|"hands the longest-firing non-alert-only problem, one per machine, to"| queue
  checker -->|"tells the person once, starting no agent, for alert-only problems"| board
  queue -->|"runs the ordinary agent on"| agent
  queue -->|"hands a protocol-marked session to"| protocol
  protocol -->|"repairs a package conflict or finishes a failed update through"| agent
  protocol -->|"asks, when the cause is unclear or a repair or retry fails, through"| board
  protocol -->|"finishes by leaving a handoff for a later answer back in"| queue
  units -->|"when one fails, starts the protocol through"| escalate
  protocol -->|"starts, to rerun the listed units in order and stop at the first failure"| retry
  retry -->|"starts each listed unit in turn"| units
  agent -->|"posts its summary to"| summary
  agent -->|"asks through"| board
  board -->|"carries the question to"| person
  person -->|"answers back into"| queue
  checker -->|"checks steady reporting and recent alerts for"| recovery
  recovery -->|"closes the reminder task, leaving any left-to-person task open, through"| board
  escalate -->|"opens a quiet task and queues a prompt in a new session, marking it for the package-conflict protocol when asked"| queue
  probeObj -->|"runs as the Kintsugi user when due, by interval or by a changed onChange text"| probeRun
  probeRun -->|"writes its reading for"| exporter
  exporter -->|"carries the reading into"| prom
  agent -->|"reruns to check the fix, recording the new reading"| probeRun
  summary -.-> g2
  g2 -.-> agent
  g2 -.-> person

  classDef gap stroke:#d33,stroke-width:3px,color:#d33
```

## Parts

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Default module | Builds Prometheus rules, probe timers and unclear alerts, the checker and session services, the direct command, the package-conflict protocol when a host sets it, and the wiring from listed build, upgrade and update units to the protocol and its retry service | [nix/kintsugi.nix](../../nix/kintsugi.nix) |
| Kintsugi binary | One Blood binary dispatched by subcommand, wrapped thinly by Nix for each service and command | [src/main.blood](../../src/main.blood), [src/common/](../../src/common/), [nix/kintsugi-bin.nix](../../nix/kintsugi-bin.nix) |
| Blood alert checker and shared escalation primitives | The checker the timer runs, dispatched as the binary's escalate-alerts subcommand through a Nix wrapper | [src/alerts/](../../src/alerts/), [src/escalate/](../../src/escalate/) |
| Blood direct reports and session runner | The direct command and session service, dispatched as the binary's escalate and repair-sessions subcommands through Nix wrappers | [src/direct_escalate/](../../src/direct_escalate/), [src/sessions/](../../src/sessions/) |
| Package-conflict protocol | Blood workflow dispatched as the `kintsugi` binary's package-conflict subcommand, with diagnosis, shared fixing rules and repair prompts, and recorded scenarios and fixes; replay asks the real diagnosing agent for each cause and fix choice | [src/protocols/package_conflict/](../../src/protocols/package_conflict/), [nix/protocols/](../../nix/protocols/), [nix/blood.nix](../../nix/blood.nix) |
| Skill | How an agent works one repair session to a verified fix | [skills/kintsugi-repair/](../../skills/kintsugi-repair/) |

## Alert checker

You get one queued prompt per new problem, with its reading, target, and runbook, instead of raw firing alerts. Alert-only problems get no prompt.

- **What goes in:** firing alerts, read live each run, plus recovery queries against recent alert history.
- **What comes out:** one queued prompt for the longest-firing non-alert-only problem on a machine with no agent working, and a try recorded at handoff, whatever the run's outcome.
- **Who uses it:** the repair session service, which runs the agent.
- Nix runs the Blood checker through a thin wrapper as `escalate-alerts`, and its shared primitives also serve the direct-report and session-runner subcommands.
- **What it relies on:** labels that pass validation, and a reachable Prometheus.
- Results with untrusted labels are rejected, counting only how many it dropped.
- A result without a `host` label is treated as belonging to this machine.
- Each problem has its own repair session, recorded beside the problem.
- The checker holds the queue: a problem that cleared while waiting never starts an agent.
- While an agent has queued work on a machine, the checker hands out no new problem there; alert-only messages are not held back.
- An alert-only problem (`notifyOnly`) gets one message to the person, saying no agent is working on it and answers start none, with no reminders and no try recorded; recovery closes it.
- A failure handling one problem is logged and does not stop later problems in that run.

## Probe objectives

A probe objective alerts like a query objective, so an agent starts only when its recorded reading is off target, unless the objective is alert-only.

- **What goes in:** each probe, as the Kintsugi user; its timer ticks at least hourly and skips until its interval has passed since the last successful run.
- With `onChange`, the tick skips until the named text changes from the hash recorded by the last successful run.
- A failed `onChange` run is due again at the next tick, rather than waiting for another change.
- **What comes out:** one number becomes the reading; nothing means no activity, and no reading reaches Prometheus.
- Failing, or printing anything but one number, keeps the last reading and is retried at the next tick.
- If not knowing goes on, an `<objective>-unclear` alert fires with the objective's alert-only setting, and the checker handles it like any other alert.
- An `onChange` probe has no too-old unclear alert.
- Its old reading stays right while the text is unchanged; failed and missing readings still alert.
- **Who uses it:** Prometheus, through the node exporter's textfile collector; an agent rechecking its fix runs the same runner, which records the new reading.
- **What it relies on:** the node exporter enabled, without which evaluation refuses a host declaring a probe objective.
- [Decisions](../../docs/decisions.md) records why rechecking records, rather than only reporting.

## Repair sessions and the agent

The agent works in the session that took the problem, and your answer comes back into that same session.

- **What goes in:** queued prompts, and answers collected from closed board tasks, which skip the queue.
- **What comes out:** agent runs, and a summary of every run posted to the repairs channel.
- **Who uses it:** the agent and the person, in the same session.
- **What it relies on:** an agent command, and a notify program for the board.
- A run that exits with an error also opens a task for the person under a separate session, whose answers start no agent.
- A protocol or handoff session instead gets its failure ask in its own session, so an answer can return with the handoff.
- A session is kept while its problem still points to it, it was used recently, or a question is open.
- Answers from the person run immediately, so a waiting session never holds up its machine.

## Asking the person

An agent that needs a decision asks through the board and ends its turn, rather than guessing.

- **What goes in:** the agent's question, carried by the board to the person.
- **What comes out:** the answer, arriving in the same session as a new prompt.
- **What it relies on:** the notify program's `ask`, `done`, and `asked` verbs.
- **What you can change:** how often the checker runs, how long before reminders, and how many tries happen first.
- Tries are counted within one remind interval, and older try records are pruned.
- A problem handed to the agent that is still firing gets a still-broken reminder once per remind interval, while it lasts.
- A question already waiting stops further asks and reminders about that problem.
- A problem that comes back after using up its tries within one remind interval goes straight to the person.

## Recovery and monitoring down

A recovered problem closes its reminder and drops its state, leaving any left-to-person task open for its return.

- **What goes in:** steady reporting, about nine load samples in ten minutes with a `host` label, and no alert in recent history.
- **What comes out:** the reminder task closed and the problem's state deleted.
- **What it relies on:** Prometheus scraping that load series about every minute.
- Recovery deliberately leaves a left-to-person task open, as [decisions](../../docs/decisions.md) records.
- When Prometheus does not answer, the checker raises a synthetic monitoring problem and hands it to an agent like any other.
- That monitoring problem closes when Prometheus answers again.

## Direct reports

Other software can report a problem without Prometheus, in a fresh session of its own.

- **What goes in:** a need, a summary, and a runbook, through the `escalate` command, optionally naming a protocol.
- **What comes out:** a quiet board task and a queued prompt, without a reading.
- **What it relies on:** the need being declared, and the agent closing the task when it judges the problem fixed.
- Direct reports skip the checker's queue, so a busy machine does not hold them back.
- A named protocol the host has not set up falls back to the ordinary agent.
- A second report naming a protocol already running for the same subject, or whose handoff question for that subject is still open, is skipped.
- A report with a different subject gets its own repair session.

## Package-conflict protocol

On a host that sets it, when a listed build, upgrade or update unit fails, the package-conflict workflow takes over from the ordinary agent.

- **What goes in:** for a build or upgrade failure, the failing unit, its logs with other machine errors, and the listed units' states.
- **What goes in, for a failed update:** that service's own log, and the host's text saying where its unfinished change is and how to finish it.
- **What comes out:** by default, nothing changed when healthy, reboot-required, or service-degraded; a retry for a transient failure.
- **What comes out, for a repair:** a fix confirmed merged upstream before any retry; for a failed update, its finished change merged before the listed units run.
- **What comes out, otherwise:** by default, a question to the person when the cause is unclear, the repair is blocked, or the retry fails or does not finish.
- A failed update skips diagnosis and the unit-state check, because its change is not in use yet and its own tooling may be the cause.
- Each failed update service gets its own repair, so two updates failing in one night are not merged into one.
- The repair agent names its fix kind in its merge report: first adapted to an intended change, then a newer upstream with the fix, otherwise a dated workaround.
- Removing, disabling or holding back anything to make a build pass is never an allowed fix; when only that would work, the person decides.
- A workaround merge is retried only when its Nix files add a `reviewBy` date, as [Workarounds](workarounds.md) requires; an undated one goes to the person unretried.
- A merge report without a known fix kind and a full revision counts as blocked, never as merged.
- A repair counts as merged when the newest upstream contains it and the revision before the repair did not, so a stale merge is asked about, not retried.
- A package conflict is an evaluating or building failure caused by the configuration. Once every system has built, a service needing another version is service-degraded, never a conflict to repair.
- **Who uses it:** the listed build and upgrade units, each named update service and, for a name ending in `@`, every instance, and direct reports naming it, on hosts that set it.
- Alerts and ordinary reports never reach it.
- **What it relies on:** the host stating the threatened need, the units and any updates with their finishing text.
- The repository defaults to the agent's directory when the host does not set it.
- It also relies on a diagnosing program and an agent command.
- The workflow runs inside the single `kintsugi` binary, reached as its package-conflict subcommand, with shared helpers beside it under `src/common/`.
- The pinned Blood compiler builds that binary at the same version the dev shell uses.
- Kintsugi itself reads the units' states and logs, fetches and checks the repository with Git, and retries through one service only its own user may start.
- **What you can change:** which update services are watched, the unit order a retry follows, the facts above, and every default below.
- What to do for each cause: repair, retry, leave or ask, set per diagnosis.
- The diagnosing, repair and fixing texts; a host's own text replaces the default, while `instructions` adds to what the repair agent is told.
- How long repair and waiting for running units may run, and the repository.
- The workflow program itself, for a host that wants different steps; the checks on a merge stay in the default program.
- The diagnosing program gets no tools and no session, so it only answers.
- Replay also asks it which fix it would choose, under the host's fixing rules, on shortened records of real failures and one invented only-removal case.
- Replay uses the host's prompts, so it can test an override; it is a tool, not a gate.
- That replay choice does not prove a full repair.
- A host that does not set the protocol has no such wiring, so its failures go to the ordinary agent.
- When it finishes, the quiet task closes and a handoff remains, so a later answer reaches the ordinary agent with what happened.

## Gaps

| Gap | What it costs you | A way to close it |
| --- | --- | --- |
| No seam joins a repair to its problem, its cause and fix, later sessions, or a later check whether it held | The only record is the summary posted to the repairs channel, and nothing checks later whether the fix held | Keep one record per repair linking those, list earlier tries for a fresh session, and report from it what is holding and what is broken |

