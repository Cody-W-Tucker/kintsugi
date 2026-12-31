# Decisions

## Recovery leaves the left-to-person task open

A problem that has used up its agent tries still needs the person after a brief recovery, so recovery (`forget_recovered_problems` and the monitoring close) closes only the `told-person` reminder and leaves `left-to-person` open until the problem returns after the remind interval, when the expired record is closed and removed. The record stores the session that created the task alongside its id, and that stored session is used for the close, because the host session may have rotated in between; pre-existing records without one fall back to the host's previous session. This is deliberate ported behavior, not a missed close.

## A missing host label means this machine

A firing alert or recovery metric without a `host` label is treated as belonging to this machine so declared objectives based on expressions such as `absent(...)` or `sum(...)` still reach an agent. Labels that fail validation are dropped and only their count is logged; label text never enters the journal. Recovery requires `node_load1` with a `host` label scraped about every minute.

## Problem identity is need plus name

A problem is identified by its need plus its alert or objective name, through the generated rule's `need` label, not by the bare name. No alert or objective name is reserved: the synthetic monitoring-down problem has no `need` label, so its state directory always differs from a declared rule named `monitoring`. Two needs may both declare an alert or objective with the same name, while one need may not reuse a name between its alerts and objectives.

## Components and coverage, not roots

What runs on a host because someone outside the project uses it is a component, the software catalog word, and a component no need explains is uncovered. Kiwari called these roots, which said nothing to a reader. `need` stays because the industry's "critical user journey" is longer and less clear, and `servedBy` and `partOf` stay so existing declarations keep working. Comparing hosts with needs lives here, where needs are defined; finding code nothing calls stays in Kiwari, because it is about code rather than what someone relies on.
