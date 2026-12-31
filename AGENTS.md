# Agent instructions

This project started from Kiwari's `nix` template.

## Map and needs

Read the manual in `docs/src/` before changing how needs, coverage, workarounds or repair connect; the No Mistakes `document` step writes it.
`deadnix` lists unused bindings, and `nix why-depends` and `nix-tree` show why one package pulls in another.
Run these tools by hand: `kiwari unused` reports only Python, Go and JavaScript.

## Done

Do not evaluate or build outputs yourself to check your work: the turn check reports untracked `.nix` files when your turn ends, and `nix flake check` and every changed output's build run in the No Mistakes pipeline.

## Kiwari

Before your first edit in a session, run `nix run --inputs-from . kiwari -- agents show` and follow its output as part of this file.
It says how a change is delivered, what the checks expect, where decisions go and how work is reported.
Do not copy its text here: it comes from the Kiwari version this project runs, so an update brings the new text with it.
Where this file says something different about this project, this file wins.
