# Kintsugi manual

Write for the person whose machines Kintsugi watches: a capable NixOS user who wants to see how its parts work together and what is still missing.
The book is public. Use general examples such as a photo library or a backup, and leave out real hosts, people, addresses and what one person's machines run.

## What each page owes the reader

- `index.md`: Why does Kintsugi exist? How do needs, coverage, workarounds and repair feed each other, and what does it expect from outside: Prometheus, an agent, a message board and NixOS?
- `needs.md`: How do I say what I rely on, and what reads each thing I say?
- `coverage.md`: How do I find what runs without a reason, and reasons nothing serves or watches anymore?
- `repair.md`: What happens between something breaking and it working again, and when am I asked?
- `workarounds.md`: How does a temporary fix get noticed, tested and removed once it is no longer needed?

## Terms

Use need, component, coverage, objective, alert, probe, workaround and repair session as `nix/needs.nix`, `nix/workarounds.nix` and `docs/decisions.md` do.
A workaround's probe and an objective's probe are different programs; say which one you mean.

## Layout

Start each page with its title as a level-one heading.
Draw maps with `flowchart TB`: the page is one narrow column, and a wide map shrinks until its labels cannot be read.
Keep at most four boxes side by side.

## Where to verify claims

- Check needs against `nix/needs.nix` and `nix/kintsugi.nix`, which turns them into Prometheus rules.
- Check coverage against `nix/kin/coverage.nix` and `src/kin/`.
- Check repair against `nix/kintsugi.nix`, `src/alerts/`, `src/direct_escalate/`, `src/escalate/`, `src/probes/` and `src/sessions/`.
- Check workarounds against `nix/workarounds.nix`, `nix/kin/workarounds.nix`, `src/kin/` and `src/probes/`.
- Check gaps against the assertions in `nix/kintsugi.nix`, which refuse what is not built yet.
- `docs/decisions.md` says which separations were chosen.

`docs/coverage.toml` requires a page for each source file. A new feature never goes in its `except` list.
