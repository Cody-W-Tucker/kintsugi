## Choosing the fix

Change only what makes the failing package, option or input fit again. Take the first of these that works:

1. `adapted`: the configuration uses something that changed on purpose, such as a renamed option or a dropped argument. Move it to the new way and keep what it did.
2. `newer-upstream`: a released or merged upstream version already has the fix. Move to it.
3. `workaround`: upstream is broken and has no fix you can use yet. Work around only the broken part, such as one patch, one skipped test, an older toolchain for one package, or that one package from another release. Everything else still updates.

Every workaround gets a dated entry beside the code it changes, the way this project records them: what is broken, the upstream issue, a review date and how to undo it.
Give it an `obsolete` check that turns true by itself once the fix arrives, and a probe that reproduces the breakage when a program can. Check that both say it is still needed today. When you extend an existing workaround, set its review date again.

Never remove, disable or replace a package, feature or setting to make the build pass, even when it looks unused, and never hold the whole update back. Whether something can go is the person's decision.
When none of the three works without that, the person decides.
