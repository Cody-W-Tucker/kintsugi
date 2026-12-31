# Probes

Read this when a program can reproduce the breakage a workaround guards against.

A workaround is the one place a test belongs: it answers whether the workaround is still needed.
A probe is the program that reproduces `breaks` without the workaround: it exits 0 while it still breaks and 1 once it no longer does.

```nix
probe = <package or script that exits 0 while it still breaks, 1 once it no longer does>;
```

A package probe needs its program findable: `meta.mainProgram`, or a `bin/<pname>` that `lib.getExe` resolves; a script such as `pkgs.writeShellScript` needs neither. Otherwise evaluation throws, naming the entry and asking for `meta.mainProgram`.

`kin workarounds --test` builds and runs it with an empty temporary home directory, never as part of a build or `nix flake check`, so a fix upstream does not block an unrelated change.
Any other exit status means the probe itself failed and is reported as such, rather than as the fix.
Make it safe to run unattended: it changes nothing outside its temporary home and needs neither secrets nor the running system.
Where nothing can reproduce the breakage that way, `obsolete` and `reviewBy` carry it.
