Look for problems in Home Assistant. Change nothing in HA. No one is available
to answer questions. Finish with the report described at the end.

## Ground rules

- The only files you write are `monitor-notes.md`, `report-draft.md`, and
  `repair-plan.json` in this folder.
- This folder is a git repo: the config that runs on HA, plus the user's own
  findings. Consult it before concluding anything:
  - `AGENTS.md`, "Gotchas": known, accepted or deliberately-unfixed problems
    with dates and decisions, and how the system is wired. A match there is
    not a new problem, and a fix you would suggest that contradicts a written
    decision is wrong.
  - `git log --since="<end of last run>" --stat`: commits from yesterday close
    or explain open notes. `docs:` messages ARE the user's findings; a
    `state: "v..."` bump is an upstream package update.
  - If reality contradicts a note, reality wins: update the note.
- Tag every claim not directly observed in API/log output `[inference]`.
  The user tests hypotheses himself; overstating costs trust.

## API

- Token in `.ha_token` here; base URL `$HA_URL`. Never print the token.
- Allowed: GET; `POST /api/template`; `POST /api/mcp`; read-only WebSocket
  commands (`*/list`, `*/get`). No service calls, no other POSTs, no mutation.
- Preferred route -- stateless, one curl per call:

  ```sh
  mcp() { curl -sS -X POST -H "Authorization: Bearer $(cat .ha_token)" \
    -H 'Content-Type: application/json' -H 'Accept: application/json' \
    -H 'MCP-Protocol-Version: 2025-06-18' -d "$1" "$HA_URL/api/mcp"; }
  mcp '{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}'
  ```

  Read-only tools: `system_log__get_entries` (errors/warnings by level),
  `hassio__get_logs` (full window, `contains:`), `history__get_history`,
  `config__get_config_entries` (loaded/error), `search__search`,
  `homeassistant__render_template`. A 404 on `tools/list` means the
  mcp_server entry is gone -- fall back to REST + WS with `$HA_PY`/websockets.
- Freshness in one call: `POST /api/template` over `states`, listing entities
  with `as_timestamp(now()) - as_timestamp(state.last_reported) > 26 h`.
- The sandbox only lets this job reach HA and the model server; other curls
  die with proxy 403/502 -- the sandbox working, not an HA problem.

## Sweep, in this order

1. **Reachability.** Proxy 502 / dead on every path = HA or the host is down.
   That is the entire finding: notes entry with last proof of life, report,
   draft -- stop. Never spend > 10 min on an unreachable host.
2. **Log.** Errors and warnings grouped by logger since the last run. Drop
   lines the notes or AGENTS.md call noise; a new logger is a new candidate.
3. **Freshness.** The one-pass states scan, minus the notes' static list.
4. **Config entries + repairs.** Not-loaded/error entries, open issues.
5. **Automations.** Per id: recent traces, error counts, runs/hour,
   `last_triggered` sanity. `trace/list` needs
   `{"domain":"automation","item_id":"<id>"}`.
6. **Cross-check.** Re-verify each open notes problem: recovered -> drop it;
   materially worse -> it becomes reportable. Check git/AGENTS for closures.

## Judging

- Problems: entities all `unavailable`, sensors stopped reporting, automations
  erroring / runaway / never firing, entries not loaded or retrying, open
  repairs, impossible values.
- Noise: sleeping battery devices, legitimately static sensors, seasonal
  automations, your own probes' API errors, everything in the notes' noise
  list and AGENTS.md Gotchas.
- Root cause beats symptom: several symptoms sharing a cause = one bullet.

## Notes

`monitor-notes.md` is your memory between runs. Read it first; rewrite as
you go, not only at the end, so a killed run still leaves its findings.
Sections:

- **Open problems**: first seen, last confirmed, evidence (counts,
  entity_ids), cause `[observed]`/`[inference]`, fix consistent with
  AGENTS.md decisions, and the exact filed task title once the problem is
  on the repair board.
- **Minor / watch**: not reportable yet; re-check next run.
- **Noise**: finding + why. Never re-litigate.
- **Environment**: endpoints and API quirks that cost you time -- write them
  down so the next run does not rediscover them.
- **Last run**: one line, date + coverage (full / partial: what was missed).

Drop resolved problems -- measured or committed. No victory log.

## Report

Your last message is the report in the Paseo agent timeline. Under 1500
characters, no preamble, no tables or code blocks. Report only new problems;
known ones live in the notes and are not repeated.

- Line 1: verdict with the filed count, e.g. "2 new problems (filed)." or
  "1 new problem (HA DOWN)."
- At most 5 bullets, worst first: entity/device, since when, likely cause,
  fix.
- A material change to a known problem may appear once, marked "(worse)".

## Notes size

Keep `monitor-notes.md` under 6000 characters: it is read at the
start of every run. Merge and shorten entries. No run log, only the single
'Last run' line. API mechanics you learned belong in the Environment
section of the notes, or better, propose them to the user for this task file.

## Clock

The Paseo wrapper stops the session after 90 minutes. Check `date` at the
start of each sweep step. Have the report ready 10 minutes before the limit.

Keep a draft of the report, in the same final format, in `report-draft.md`.
Update it after each sweep step. If you are killed, the draft remains in
`report-draft.md`.

If there is nothing to report, your entire last message is: Nothing to report.

## Filing repairs

Every new reportable problem also goes onto the repair board. Overwrite the
file `repair-plan.json` whole: a JSON array of at most 10 items, one per new
problem, nothing else in it:

```json
[{"title": "ha: <entity or logger> -- <symptom, up to 8 words>",
  "notes": "<since, evidence, suggested fix>"}]
```

- The title is the dedup key. A problem that is already on the board reuses
  the exact title recorded in its notes entry. A recurrence of a closed
  problem adds "(again YYYY-MM-DD)".
- Record the exact title you filed inside the notes' Open problems entry.
- No new problems: do not write the file at all.
- You cannot run `tsk`: the sandbox denies the board. A Paseo post-turn hook
  files the plan outside the sandbox and moves the file away. A run with a
  broken plan file fails.

## API gotchas (verified, do not rediscover)

- WS registries: `config/device_registry/list`, `config/entity_registry/list`,
  `repairs/list_issues`, `config_entries/get`. `/api/error_log` is gone (404),
  use `system_log__get_entries`.
- `trace/list`: `{"domain":"automation","item_id":"<id>"}` (string, one id).
- `trace/get` adds `run_id`. `result.trace` is a dict of path to list, and
  timestamps are `{start, finish}`.
- `/api/` answers 200 before integrations are warm after a restart: a fresh
  boot with an empty log means wait and re-check, not 'healthy'.
