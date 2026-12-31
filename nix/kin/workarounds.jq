(add // [])
| map(.fixed = (.probe != null and (.probe.program | IN($fixed[]))) | .gone = (.obsolete or .fixed))
| group_by(.name)
| map({
    name: .[0].name,
    hosts: (map(.host) | unique),
    reviewBy: (map(.reviewBy) | min),
    keeps: ([.[].keeps | values] | unique),
    needed: ([.[] | select(.gone | not) | .host] | unique),
    gone: [.[] | select(.gone)],
    due: [.[] | select(.reviewBy <= $today)],
    entry: .[0]
  })
| sort_by(.reviewBy, .name) as $all
| [
    $all[]
    | if (.gone | length) > 0 and (.needed | length) == 0 then
        "  " + (.gone[0] | if .fixed then .messages.fixed else .messages.obsolete end)
      elif (.gone | length) > 0 then
        "  Workaround `\(.name)` is no longer needed on \([.gone[].host] | unique | join(", ")), but still is on \(.needed | join(", ")). Keep its code while any host needs it."
          + (if (.due | length) > 0 then " " + .due[0].messages.due else "" end)
      elif (.due | length) > 0 then "  " + .due[0].messages.due
      else empty
      end
  ] as $act
| "\($all | length) workarounds, soonest review first:",
  ($all[]
    | "  \(.reviewBy) \(.name) (\(.hosts | join(", "))), "
      + (if (.keeps | length) == 0 then "names no need" else "keeps \(.keeps | join(", "))" end)
      + (if .entry.probe == null then "" elif $tested then ", tested" else ", has a test" end)),
  (if ($act | length) == 0 then "", "None is past its review date or known to be unneeded." else "", "Act on these:", $act[] end)
