# Introduction

NixOS installs the software a configuration declares.
Kintsugi covers what that cannot say: what a person relies on each service for, and how anyone would know it stopped.

A need states the experience in the person's terms.
Alerts and query objectives turn part of that experience into rules Prometheus evaluates.
When a rule fires, the checker hands one problem per machine at a time to an agent, and the person's answer returns to that problem's repair session.
Coverage reports compare what a host runs with the needs that explain it.
Workarounds record temporary fixes beside the code they change, keep a need met, and get noticed and removed.

## How it fits together

```mermaid
flowchart TB
person["You"]
needs["Needs<br/>what you rely on"]
workarounds["Workarounds<br/>temporary fixes with a review date"]
coverage["Coverage<br/>what runs, and why"]
prometheus["Prometheus"]
checker["Alert checker"]
agent["Agent in a repair session"]
board["Message board"]
system["Configuration or<br/>running system"]

person -->|"declares"| needs
person -->|"declares"| workarounds
workarounds -->|"keep a need met"| needs
needs -->|"explain components to"| coverage
coverage -->|"shows what is unexplained to"| person
needs -->|"become rules, except probe objectives, in"| prometheus
prometheus -->|"fires alerts, or does not answer"| checker
checker -->|"hands the longest-firing problem, one per machine, to"| agent
workarounds -->|"warn at build time that they should be removed"| system
agent -->|"repairs"| system
agent -->|"asks and reports on"| board
board <-->|"questions and answers"| person
board -->|"returns the answer to the same session"| agent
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
