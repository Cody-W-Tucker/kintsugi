# Decisions

## Recovery leaves the left-to-cody task open

A problem that has used up its agent tries still needs the person after a brief recovery, so recovery (`forget_recovered_problems` and the monitoring close) closes only the `told-cody` reminder and leaves `left-to-cody` open until the problem returns after the remind interval, when the expired record is closed and removed. This is deliberate ported behavior, not a missed close.
