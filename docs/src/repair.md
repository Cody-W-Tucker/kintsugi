A firing alert becomes a message to an agent, in a session that waits for the person's answer.
The same session carries tries, reminders, and recovery, so a problem keeps one thread from first firing to fixed.

```mermaid
flowchart LR
  prom["Prometheus firing alerts"]
  checker["Alert checker, on a timer"]
  queue["Repair session queue per host"]
  agent["Agent command"]
  board["Message board via notify program"]
  person["Person answers or dismisses"]
  summary["Summary posted to repairs channel"]
  escalate["escalate, for direct reports"]
  nightly["Nightly workaround check"]
  recovery["Recovery: alert gone, host reporting steadily"]
  probeObj["Probe objective declared in a need"]
  g1["GAP: probe objectives are refused, not run"]:::gap
  g2["GAP: no record of each repair's cause, fix, and whether it held"]:::gap

  prom -->|"hands firing problems to"| checker
  checker -->|"queues one prompt per session for"| queue
  queue -->|"runs the agent on"| agent
  agent -->|"posts its summary to"| summary
  agent -->|"asks through"| board
  board -->|"carries the answer to"| person
  person -->|"answers back into"| queue
  checker -->|"checks steady reporting and recent alerts for"| recovery
  recovery -->|"closes the reminder task, leaving any left-to-person task open, through"| board
  escalate -->|"opens a quiet task and queues a prompt in a new session"| queue
  nightly -->|"queues prompts for new due entries in a new session"| queue
  probeObj -.-> g1
  g1 -.-> checker
  summary -.-> g2
  g2 -.-> agent
  g2 -.-> person

  classDef gap stroke:#d33,stroke-width:3px,color:#d33
```

## Parts

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Default module | Builds Prometheus rules, the checker and session services, and the direct command | [nix/kintsugi.nix](../../nix/kintsugi.nix) |
| Escalation scripts | Checker, session runner, direct reports, and shared message building | [nix/escalate/](../../nix/escalate/) |

## Alert checker

You get one queued prompt per new problem, with its reading, target, and runbook, instead of raw firing alerts.

- **What goes in:** firing alerts, plus recovery queries against recent alert history.
- **What comes out:** one queued prompt per new problem, and a try recorded at handoff, whatever the run's outcome.
- **Who uses it:** the repair session service, which runs the agent.
- **What it relies on:** labels that pass validation, and a reachable Prometheus.
- Results with untrusted labels are rejected, counting only how many it dropped.
- A result without a `host` label is treated as belonging to this machine.
- Problems group by host into that host's current repair session.

## Repair sessions and the agent

The agent works in the session that took the problem, and your answer comes back into that same session.

- **What goes in:** queued prompts, and answers collected from closed board tasks.
- **What comes out:** agent runs, and a summary of every run posted to the repairs channel.
- **Who uses it:** the agent and the person, in the same session.
- **What it relies on:** an agent command, and a notify program for the board.
- A run that exits with an error also opens a task for the person under a separate session.
- Answers to that task start no agent, so it cannot send the problem back in circles.
- Sessions are kept while referenced, recent, or holding an open question.

## Asking the person

An agent that needs a decision asks through the board and ends its turn, rather than guessing.

- **What goes in:** the agent's question, carried by the board to the person.
- **What comes out:** the answer, arriving in the same session as a new prompt.
- **What it relies on:** the notify program's `ask`, `done`, and `asked` verbs.
- **What you can change:** how often the checker runs, how long before reminders, and how many tries happen first.
- Tries are counted within one remind interval, and older try records are pruned.
- A problem handed to the agent that is still firing gets a still-broken reminder once per remind interval, while it lasts.
- A question already waiting stops further asks and reminders about that problem.
- When a problem comes back after recovering and its earlier tries are used up, the interval from the earlier ask has already been running.
- That interval is not restarted by the return, so the person is asked under "keeps coming back" instead of the agent getting fresh tries.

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

- **What goes in:** a need, a summary, and a runbook, through the `escalate` command.
- **What comes out:** a quiet board task and a queued prompt, without a reading.
- **What it relies on:** the need being declared, and the agent closing the task when it judges the problem fixed.

## Gaps

| Gap | What it costs you | A way to close it |
| --- | --- | --- |
| Probe objectives are refused, not run | Checks that need running a program cannot be declared | Schedule each probe at its interval and feed its reading to the checker |
| No record of each repair's cause, fix, and whether it held (`kin seams`) | The only record is the summary posted to the repairs channel, and nothing checks later whether the fix held | Keep one record per repair, list earlier tries for a fresh session, and report from it with `kin status`: what's holding and what's broken |

