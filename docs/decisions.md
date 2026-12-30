# Decisions

## Recovery leaves the left-to-cody task open

A problem that has used up its agent tries still needs the person after a brief recovery, so recovery (`forget_recovered_problems` and the monitoring close) closes only the `told-cody` reminder and leaves `left-to-cody` open until the problem returns after the remind interval, when the expired record is closed and removed. This is deliberate ported behavior, not a missed close.

## The `monitoring` alert name is reserved

The synthetic monitoring-down problem uses the `monitoring` alert name, so a user alert or objective with that name is rejected at evaluation instead of sharing its problem state.
