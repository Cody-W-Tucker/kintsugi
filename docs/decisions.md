# Decisions

## Recovery leaves the left-to-person task open

A problem that has used up its agent tries still needs the person after a brief recovery, so recovery (`forget_recovered_problems` and the monitoring close) closes only the `told-person` reminder and leaves `left-to-person` open until the problem returns after the remind interval, when the expired record is closed and removed. The record stores the session that created the task alongside its id, and that stored session is used for the close, because the problem's session may have rotated in between. This is deliberate ported behavior, not a missed close.

## A missing host label means this machine

A firing alert or recovery metric without a `host` label is treated as belonging to this machine so declared objectives based on expressions such as `absent(...)` or `sum(...)` still reach an agent. Labels that fail validation are dropped and only their count is logged; label text never enters the journal. Recovery requires `node_load1` with a `host` label scraped about every minute.

## Problem identity is need plus name

A problem is identified by its need plus its alert or objective name, through the generated rule's `need` label, not by the bare name. No alert or objective name is reserved: the synthetic monitoring-down problem has no `need` label, so its state directory always differs from a declared rule named `monitoring`. Two needs may both declare an alert or objective with the same name, while one need may not reuse a name between its alerts and objectives.

## Components and coverage, not roots

What runs on a host because someone outside the project uses it is a component, the software catalog word, and a component no need explains is uncovered. Kiwari called these roots, which said nothing to a reader. `need` stays because the industry's "critical user journey" is longer and less clear, and `servedBy` and `partOf` stay so existing declarations keep working. Comparing hosts with needs lives here, where needs are defined; finding code nothing calls stays in Kiwari, because it is about code rather than what someone relies on.

## Workarounds live here, whole

A workaround runs out because time passed or upstream moved, not because of a change under review, and then someone has to act. That is what Kintsugi does, so declaring, noticing and removing workarounds are all here. They came from Kiwari, which offered them to any flake; every real entry was in a NixOS or Home Manager configuration, so only those are supported.

Probes run from `kin workarounds --test`, including the objective's `--json` run, and never as a flake check, because a fix upstream should start a removal rather than fail the checks of an unrelated change. Builds warn by the date of the last commit, so one commit always warns the same way, while `kin workarounds` uses today's date, so a quiet repository cannot hide an overdue one.

Only an update makes a workaround unnecessary, so a changed `flake.lock` is what runs the probes: an objective counts the workarounds to act on, once for each lock file a system starts running with. The reading then alerts and hands over like any other problem, with its tries, questions and recovery. A nightly check existed for a day and was removed, because it ran when nothing had been updated, and a separate service with its own record of what it had handed out was rejected as a second escalation path.

The reading comes from `kin` on the newest commit of every host, rather than from probes built into each system. A probe in the system would stop an update whenever the probe itself does not build, and a host without monitoring would never report. A workaround that another host still needs does not count, since its code has to stay.

## One problem per agent, one at a time

Each problem has its own repair session, and a machine's next problem is handed out only when no agent is working on that machine. Earlier, one session per machine received every open problem, which gave an agent too much to hold and mixed unrelated faults into one conversation.

The checker holds the queue rather than the session runner, because it reads what is firing right now each time. A problem whose shared cause an earlier agent fixed has stopped firing by its turn, so no agent starts for it. The longest-firing problem goes first. Answers from the person skip the queue, so a session waiting for one never holds up the machine and an answer never waits for another repair. Problems reported directly with `escalate` skip it too, since nothing fires that could be read again later.

## Probes are run by timers, and rechecking records

A timer runs each probe and writes its reading for the Prometheus node exporter, so probe objectives alert, queue and recover exactly like query objectives, and an agent starts only once a reading is off target.
An `onChange` probe instead runs once per changed text, with an hourly tick that only compares its recorded hash, and no too-old unclear alert because the old reading stays right while nothing changes. A probe that fails keeps its last reading, because not knowing is neither met nor recovered, and raises its own `<objective>-unclear` alert if it goes on. A probe that prints nothing drops the reading, so a quiet service does not look broken.

The command an agent is given to check its work is the one the timer runs, and it records what it finds. Otherwise a probe that runs every 30 days would keep its alert firing for a month after the fix.

## Alert-only is set per alert

`notifyOnly` sends the person one message and starts no agent. It suits an alert whose failures are not understood yet: the person learns what really breaks before deciding what an agent should do about it. It is a setting on each alert or objective rather than on the machine, so trying one out changes nothing for the rest. The message is sent once and closed on recovery, with no reminders, because the person already has it. It does not wait for an agent busy on the same machine, since nothing is being repaired. A probe objective's `-unclear` alert follows the same setting.
