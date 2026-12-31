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
  runner["Probe objective runner"]
  status["kin status view"]
  history["Tried-before listing"]
  g1["GAP: probe objectives are refused, not run"]:::gap
  g2["GAP: no view of problems, tries, or open questions"]:::gap
  g3["GAP: earlier tries are not listed for a fresh session"]:::gap

  prom -->|"hands firing problems to"| checker
  checker -->|"queues one prompt per session"| queue
  queue -->|"runs the agent on"| agent
  agent -->|"posts its summary to"| summary
  agent -->|"asks through"| board
  board -->|"carries the answer to"| person
  person -->|"answers back into"| queue
  runner -.-> g1
  g1 -.-> checker
  status -.-> g2
  g2 -.-> checker
  history -.-> g3
  g3 -.-> agent

  classDef gap stroke:#d33,stroke-width:3px,color:#d33
```

## Parts

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Default module | Builds Prometheus rules, the checker and session services, and the direct command | [nix/kintsugi.nix](../../nix/kintsugi.nix) |
| Escalation scripts | Checker, session runner, direct reports, and shared message building | [nix/escalate/](../../nix/escalate/) |

## Alert checker

The checker runs on a timer and reads Prometheus's firing alerts.
It rejects results with untrusted labels, counting only how many it dropped.
A result without a `host` label is treated as belonging to this machine.
Problems group by host into that host's current repair session.

- **What goes in:** firing alerts, plus recovery queries against recent alert history.
- **What comes out:** one queued prompt per new problem, with its reading, target, and runbook.
- **Who uses it:** the repair session service, which runs the agent.
- **What it relies on:** labels that pass validation, and a reachable Prometheus.

## Repair sessions and the agent

Prompts queue as files in a session directory.
The session service runs the agent with the session id and the prompt on stdin.
The agent's summary is posted to the repairs channel.
A failed run is recorded as a failed try, and the person gets a task about it.
Sessions are kept while referenced, recent, or holding an open question.

- **What goes in:** queued prompts, and answers collected from closed board tasks.
- **What comes out:** agent runs, posted summaries, and a record of each try.
- **Who uses it:** the agent and the person, in the same session.
- **What it relies on:** an agent command, and a notify program for the board.

## Asking the person

An agent that needs a decision asks through the board and ends its turn.
The answer arrives in the same session as a new prompt.
When tries run out, the checker instead leaves the problem to the person after the remind interval.
After being handed to the agent and left for that interval, it sends one still-broken reminder.
A question already waiting stops further asks about that problem.

- **What you can change:** how often the checker runs, how long before reminders, and how many tries happen first.
- **What it relies on:** the notify program's `ask`, `done`, and `asked` verbs.

## Recovery and monitoring down

A problem clears when its host reports steadily and its alert is gone from recent history.
Steady reporting needs about nine load samples in ten minutes, with a `host` label.
Recovery closes the reminder task and deletes the problem's state.
It deliberately leaves a left-to-person task open, as [decisions](../../docs/decisions.md) records.
When Prometheus does not answer, the checker raises a synthetic monitoring problem instead.

## Direct reports

Other software can report a problem without Prometheus.
The package exposes a command taking a need, a summary, and a runbook.
It refuses a need that is not declared.
It opens a quiet board task and queues the same kind of prompt, without a reading.
The agent closes that task when it judges the problem fixed.

## Gaps

| Gap | What it costs you | A way to close it |
| --- | --- | --- |
| Probe objectives are refused, not run | Checks that need running a program cannot be declared | Schedule each probe at its interval and feed its reading to the checker |
| No view of problems, tries, or open questions | State sits in service files and logs, not in one report | A `kin status` command reading the checker and session state |
| Earlier tries are not listed for a fresh session | A new session can repeat a fix that already failed | List past summaries and tries when building each prompt |
