# Introduction

NixOS installs the software a configuration declares.
Kintsugi covers what that cannot say: what a person relies on each service for, and how anyone would know it stopped.

A need states the experience in the person's terms.
Alerts and query objectives turn part of that experience into rules Prometheus evaluates.
When a rule fires, the checker hands the problem to an agent, and the person's answer returns to the same repair session.
Coverage reports compare what a host runs with the needs that explain it.
Workarounds record temporary fixes beside the code they change, keep a need met, and get noticed and removed.

## How it fits together

```mermaid
flowchart LR
  person["Person declares beside the code"]
  needs["Needs: experience, alerts, objectives"]
  coverage["Coverage: what runs, and why"]
  prometheus["Prometheus evaluates the rules"]
  checker["Alert checker reads firing alerts"]
  agent["Agent works in a repair session"]
  board["Message board carries questions and summaries"]
  workarounds["Workarounds: temporary fixes with a review date"]
  nightly["Nightly check runs kin workarounds --test"]
  kin["kin lists workarounds against today"]
  system["Configuration or running system"]

  person -->|"declares beside the code"| needs
  needs -->|"is read by evaluation"| coverage
  needs -->|"becomes rules, except probe objectives, that"| prometheus
  prometheus -->|"fires alerts to"| checker
  prometheus -->|"does not answer, so the checker hands a monitoring problem to"| agent
  checker -->|"hands each problem to"| agent
  agent -->|"asks and posts summaries through"| board
  board -->|"shows questions to"| person
  person -->|"answers on"| board
  board -->|"carries the answer back into the same repair session with"| agent
  agent -->|"changes"| system
  person -->|"declares beside the changed code"| workarounds
  workarounds -->|"keeps a need met"| needs
  nightly -->|"runs probes and lists entries due in a fresh clone through"| kin
  kin -->|"lists due workarounds from"| workarounds
  nightly -->|"hands new entries to"| agent
  coverage -->|"shows unexplained components to"| person
```

Probe objectives are the exception in that map.
The schema accepts an objective whose reading comes from a probe program.
The default module refuses evaluation while any need declares one.
[Repair](repair.md) draws that gap where a runner would sit.

## What it expects from outside

- Prometheus, enabled on the host, evaluating the generated rules.
- Prometheus scraping a load series with a `host` label about every minute, so recovery can be seen.
- An agent program that takes a session id, reads a prompt on stdin, and prints a summary.
- A notify program with the message-board verbs, described under `services.kintsugi.notify.command`.
- NixOS hosts in a flake, which `kin` evaluates to read components and needs.

## Pages

| Page | What its map shows |
| --- | --- |
| [Needs](needs.md) | How a need is declared, and what reads each part of it |
| [Coverage](coverage.md) | How running components are compared with the needs that explain them |
| [Repair](repair.md) | How a firing alert becomes an agent task, a question, or a recovery |
| [Workarounds](workarounds.md) | How a temporary fix is declared, tested, and removed |
