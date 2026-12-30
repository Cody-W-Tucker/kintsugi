# Decisions

## Recovery leaves the left-to-cody task open

A problem that has used up its agent tries still needs the person after a brief recovery, so recovery (`forget_recovered_problems` and the monitoring close) closes only the `told-cody` reminder and leaves `left-to-cody` open until the problem returns after the remind interval, when the expired record is closed and removed. This is deliberate ported behavior, not a missed close.

## Problem identity is need plus name

A problem is identified by its need plus its alert or objective name, through the generated rule's `need` label, not by the bare name. No alert or objective name is reserved: the synthetic monitoring-down problem has no `need` label, so its state directory always differs from a declared rule named `monitoring`. Two needs may both declare an alert or objective with the same name, while one need may not reuse a name between its alerts and objectives.
