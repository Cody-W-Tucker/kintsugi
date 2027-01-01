(add // [])
| map(.fixed = (.probe != null and ([.name, .host, .probe.attr, .probe.program] | IN($fixed[]))) | .gone = (.obsolete or .fixed))
| group_by([.name, .scope])
| map({
    name: .[0].name,
    scope: .[0].scope,
    hosts: (map(.host) | unique),
    reviewBy: (map(.reviewBy) | min),
    keeps: ([.[].keeps | values] | unique),
    needed: ([.[] | select(.gone | not) | .host] | unique),
    gone: [.[] | select(.gone)],
    due: [.[] | select(.reviewBy <= $today)],
    hasProbe: any(.[]; .probe != null)
  })
| map(
    .act = (
      if (.gone | length) > 0 and (.needed | length) == 0 then
        ([.gone[] | if .fixed then .messages.fixed else .messages.obsolete end] | unique)
      elif (.gone | length) > 0 then
        [
          "Workaround `\(.name)` is no longer needed on \([.gone[].host] | unique | join(", ")), but still is on \(.needed | join(", ")). Keep its code while any host needs it."
            + (if (.due | length) > 0 then " " + ([.due[].messages.due] | unique | join(" ")) else "" end)
        ]
          + ([.gone[] | if .fixed then .messages.fixed else .messages.obsolete end] | unique)
      elif (.due | length) > 0 then
        ([.due[].messages.due] | unique)
      else []
      end
    )
  )
| sort_by(.reviewBy, .name, .scope) as $all
| if $json then
    [
      $all[]
      | ([.name as $name | .scope as $scope | $unclear[] | select(.name == $name and .scope == $scope) | .text] | unique) as $texts
      | .act = (
          if (.needed | length) > 0 and (.due | length) == 0 then
            if ($texts | length) > 0 and (.gone | length) > 0 then [.act[0]] + $texts else $texts end
          else .act + $texts
          end
        )
      | select(.act != [])
      | {name, scope, hosts, act}
    ]
  else
    [$all[].act[] | "  " + .] as $act
    | "\($all | length) workarounds, soonest review first:",
  ($all[]
    | . as $e
    | "  \($e.reviewBy) \($e.name) (\($e.hosts | join(", ")))"
      + (if ([$all[] | select(.name == $e.name) | .scope] | unique | length) > 1 then " [\($e.scope)]" else "" end)
      + ", "
      + (if ($e.keeps | length) == 0 then "names no need" else "keeps \($e.keeps | join(", "))" end)
      + (if $e.hasProbe then (if $tested then ", tested" else ", has a test" end) else "" end)),
  (if ($act | length) == 0 then "", "None is past its review date or known to be unneeded." else "", "Act on these:", $act[] end)
  end
