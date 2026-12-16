# shellcheck shell=bash
# shellcheck disable=SC2154  # the parameters below are assigned by the sourcing job
# Shared harness for the scheduled omp agent jobs on gza (ha-monitor,
# ha-update, nwa-health). A job sets the parameters, defines the hooks, and
# calls agent_main.
#
# Invariants:
# - State: $state holds started, skipped, quiet, summary.md, result,
#   failures, and the runs/<ts>/ archives (30 days). The agent cannot write
#   there, because it must not rewrite the result the report reads.
# - Log line: one dated line per run in ~/Library/Logs/<job>.log
#   ("%Y-%m-%d %H:%M <job> <msg>", and part 5 of the check task parses
#   them). Every exit writes an archive. A preflight skip is also a run.
# - Kill timer: launchd has no timeout. A loop stops the run at the limit,
#   and the killed marker keeps a timeout apart from a crash.
# - Report: the ntfy send runs unsandboxed. A clean success sends nothing,
#   a new failure sends one high-priority message, a failure that lasts
#   resends at low priority, and recovery sends once more at normal
#   priority.
#
# Parameters every job sets: job_name (title for agent, log, and ntfy),
# repo_label and repo_dir (the repo that gives context to the preflight),
# state (~/.local/state/agent-jobs/<job>), work (the agent's dir), draft
# (the file where the agent keeps the result in final format), ntfy_file,
# log, model, timeout_min, quiet_answer, and quiet_norm, its form with
# whitespace and asterisks removed.
# Values with defaults: stale_days=1 (the report's window for old state),
# notes and notes_limit (a job sets these when it keeps notes across runs,
# and the report then checks that they were rewritten),
# profile_base=$repo/nono/omp.json, nono_mode=run (the supervised mode where
# the network allow-list filters) or wrap (no proxy. ssh works there, so no
# job may use it), usage_extra.
#
# Hooks a job defines: job_preflight (write $state/skipped and exit 0 to
# skip; writing quiet, result, and summary.md instead exits as "nothing to
# do" without the cost of a model load), job_profile (print the generated
# nono profile), job_setup (the job exports after the common
# PATH/TMPDIR/Bun cache), job_prompt, job_postrun (runs outside the sandbox
# after a clean agent run; a non-zero rc turns the run into a failure).
#
# Dry-run switch: an env var named after the job in upper case with _DRYRUN
# appended (HA_MONITOR_DRYRUN, ...).

agent_heartbeat() { # One dated line per run. Part 5 of the check task parses them.
  mkdir -p "$(dirname "$log")"
  printf '%s %s %s\n' "$(date '+%Y-%m-%d %H:%M')" "$job_name" "$1" >>"$log"
  if [ "$(wc -l <"$log")" -gt 250 ]; then
    tail -n 200 "$log" >"$log.tmp" && mv "$log.tmp" "$log"
  fi
}

agent_archive() {
  local rc=$?
  local run f
  run="$state/runs/$(date -r "$(cat "$state/started" 2>/dev/null || date +%s)" +%F_%H%M)"
  mkdir -p "$run"
  for f in result skipped quiet summary.md agent.err; do
    [ -e "$state/$f" ] && cp -p "$state/$f" "$run/"
  done
  [ -e "$draft" ] && cp -p "$draft" "$run/"
  if [ -n "${notes:-}" ] && [ -e "$notes" ]; then cp -p "$notes" "$run/"; fi
  find "$state/runs" -mindepth 1 -maxdepth 1 -mtime +30 -exec rm -rf {} + 2>/dev/null
  if [ -e "$state/skipped" ]; then
    agent_heartbeat "skipped: $(head -c 120 "$state/skipped" | tr '\n' ' ')"
  elif [ "$(cut -d' ' -f1 "$state/result" 2>/dev/null)" = success ]; then
    agent_heartbeat "ok: $(grep -m1 -v '^[[:space:]]*$' "$state/summary.md" 2>/dev/null | head -c 120)"
  else
    agent_heartbeat "failed: $(cat "$state/result" 2>/dev/null || echo "no result (killed) rc=$rc")"
  fi
}

# The HA reachability preflight that both HA jobs share: the token file and
# one API call. curl reads the token from a file descriptor. The token never
# enters the environment or argv.
agent_ha_preflight() {
  if [ -z "$ha_host" ]; then
    echo "no HA address at ~/.config/ha/host. Write it once: echo <lan-address> > ~/.config/ha/host. The nwa HA repo .env carries it" \
      >"$state/skipped"
    exit 0
  fi
  if [ ! -r "$token" ]; then
    echo "no HA token at $token. Copy it from nwa: scp nwa:Documents/code/homeassistant/.ha_token $token" \
      >"$state/skipped"
    exit 0
  fi
  if ! curl -fsS -m 60 -H @<(printf 'Authorization: Bearer %s\n' "$(< "$token")") \
      "$ha_url/api/" >/dev/null 2>"$state/skipped"; then
    echo "Home Assistant API not reachable at $ha_url" >>"$state/skipped"
    exit 0
  fi
  rm -f "$state/skipped"
}

agent_run() {
  mkdir -p "$state/runs"
  trap agent_archive EXIT
  rm -f "$state"/{skipped,quiet,summary.md,result,agent.err,killed}
  date +%s >"$state/started"

  # Preflight. The repo probe separates a missing file from an unreadable
  # file. A launchd job that TCC blocks on ~/Documents sees EPERM where the
  # terminal saw the files. job_preflight handles the job-specific
  # reachability and secrets.
  if [ ! -d "$repo_dir" ]; then
    echo "$repo_label missing at $repo_dir. Clone it or move the job's context elsewhere" \
      >"$state/skipped"
    exit 0
  fi
  repo_probe=$(ls "$repo_dir" 2>&1 >/dev/null)
  case $repo_probe in
    *"Operation not permitted"*)
      echo "$repo_label unreadable: Operation not permitted on $repo_dir. TCC denies the launchd job ~/Documents. Grant Full Disk Access to /bin/bash, or move the repo" \
        >"$state/skipped"
      exit 0 ;;
  esac
  job_preflight

  # The job's nono profile. The code builds it here, so it can never differ
  # from the base it comes from, and it validates before anything launches.
  job_profile >"$profile_out" || exit 1
  nono profile validate "$profile_out" >/dev/null || {
    echo "the generated job profile does not validate" >"$state/skipped"; exit 1; }

  # The sandboxed omp needs the same environment the interactive wrappers
  # export: the tool PATH (the profile blocks the shell configs that set it),
  # the Bun cache inside the allowed ~/.omp, and an allowed temp dir. The job
  # adds the rest in job_setup.
  PATH="$HOME/.local/bin:/opt/homebrew/bin:/opt/homebrew/sbin:/usr/bin:/bin:/usr/sbin:/sbin"
  export PATH
  TMPDIR="$HOME/.cache/nono-tmp/omp"
  mkdir -p "$TMPDIR"; export TMPDIR
  export BUN_INSTALL_CACHE_DIR="$HOME/.omp/cache/bun-install"
  job_setup

  local prompt
  prompt="$(job_prompt)"

  cd "$work" || {
    echo "cannot enter the work dir $work" >>"$state/skipped"; exit 0; }
  rm -f "$draft"
  nono "$nono_mode" --allow-cwd --profile "$profile_out" -- \
    /usr/local/bin/omp-unsandboxed -p --no-session --approval-mode=yolo \
    --model "$model" "$prompt" \
    >"$state/summary.md" 2>"$state/agent.err" &
  local job=$! elapsed=0 limit=$((timeout_min * 60)) rc=0
  # The kill switch: launchd has no TimeoutStartSec.
  while kill -0 "$job" 2>/dev/null && [ "$elapsed" -lt "$limit" ]; do
    sleep 10; elapsed=$((elapsed + 10))
  done
  if kill -0 "$job" 2>/dev/null; then
    : >"$state/killed"
    kill -TERM "$job" 2>/dev/null
    sleep 30
    kill -KILL "$job" 2>/dev/null
  fi
  wait "$job"; rc=$?

  if [ -e "$state/killed" ]; then
    echo "timeout $rc" >"$state/result"
  elif [ "$rc" -eq 0 ]; then
    if job_postrun; then
      echo "success $rc" >"$state/result"
      rm -f "$draft"
    else
      rc=1
      echo "failed postrun" >"$state/result"
    fi
  else
    echo "failed $rc" >"$state/result"
  fi
  exit "$rc"
}

agent_report() {
  if [ ! -d "$state" ]; then
    echo "No state directory at $state. The job has never run. Run: mise run $job_name" >&2
    exit 1
  fi
  cd "$state" || exit 1
  local attention="" quiet="" finished="" ran=""
  local run="" failures recovered="" msg="" notes_err="" title="" priority=3
  local stale_text="24 hours" first
  [ "$stale_days" -gt 1 ] && stale_text="$stale_days days"

  if [ ! -e started ] || [ $(( $(date +%s) - $(<started) )) -gt $(( stale_days * 86400 )) ]; then
    run="did not run in the last $stale_text"; attention=1
  elif launchctl print "gui/$(id -u)/dev.mise.$job_name" 2>/dev/null \
      | grep -q 'state = running'; then
    run="still running"; attention=1
  elif [ -e quiet ]; then
    run="nothing to do ($(head -c 300 quiet))"; quiet=1
  elif [ -s skipped ]; then
    run="skipped: $(head -c 300 skipped)"; attention=1
  elif [ "$(cut -d' ' -f1 result 2>/dev/null)" = success ]; then
    run="finished"; finished=1; ran=1
    first=$(grep -m1 -v '^[[:space:]]*$' summary.md 2>/dev/null | tr -d '[:space:]*')
    [ "$first" = "$quiet_norm" ] && quiet=1
  else
    run="failed ($(cat result 2>/dev/null || echo "no result"))"; attention=1; ran=1
  fi

  failures=$(cat failures 2>/dev/null || echo 0)
  if [ -n "$attention" ]; then
    failures=$((failures + 1)); echo "$failures" >failures
    [ "$failures" -gt 1 ] && run="$run. $failures runs in a row"
  elif [ "${failures:-0}" -gt 0 ]; then
    run="$run. Recovered after $failures failed runs"; recovered=1
    rm -f failures
    failures=0
  fi

  msg="**Run:** $run"

  # Small models say they updated a file without doing it. A job with no
  # notes file has no audit target, so notes_err stays empty there.
  if [ -n "$ran" ] && [ -n "${notes:-}" ]; then
    if [ ! "$notes" -nt started ]; then
      notes_err="not rewritten in this run"
    elif [ "$(wc -c <"$notes" 2>/dev/null || echo 0)" -gt "$notes_limit" ]; then
      notes_err="$(wc -c <"$notes") characters, over the limit of $notes_limit"
    fi
    [ -n "$notes_err" ] && msg="$msg"$'\n\n'"**Notes:** $notes_err"
  fi

  if [ -n "$quiet" ] && [ -z "$attention" ] && [ -z "$recovered" ] && [ -z "$notes_err" ]; then
    echo "$msg"
    echo "Nothing to report. No notification."
    exit 0
  fi

  if [ -s summary.md ] && [ -n "$finished" ]; then
    msg="$msg"$'\n\n'"**Agent:**"$'\n'"$(head -c 2000 summary.md)"
  elif [ -s "$draft" ] && [ "$draft" -nt started ]; then
    msg="$msg"$'\n\n'"**Agent's draft (unfinished):**"$'\n'"$(head -c 2000 "$draft")"
  fi

  if [ "${failures:-0}" -gt 1 ]; then
    title="$job_name: still failing"; priority=2
  elif [ -n "$attention" ]; then
    title="$job_name: needs attention"; priority=4
  else
    title="$job_name"; priority=3
  fi

  local dry_var
  dry_var="$(printf '%s' "$job_name" | tr '[:lower:]-' '[:upper:]_')_DRYRUN"
  if [ "${!dry_var:-}" = 1 ]; then
    printf 'dry-run (title: %s, priority: %s):\n%s\n' "$title" "$priority" "$msg"
    exit 0
  fi
  if [ ! -r "$ntfy_file" ]; then
    echo "no ntfy topic at $ntfy_file. Copy it from nwa, sops secret ntfy_topic" >&2
    exit 1
  fi
  printf '%s' "$msg" | head -c 3900 | curl -fsS \
    -H "Title: $title" -H "Priority: $priority" -H "Markdown: yes" \
    --data-binary @- \
    "https://ntfy.sh/$(<"$ntfy_file")"
}

agent_main() {
  : "${stale_days:=1}" "${nono_mode:=run}"
  : "${profile_out:=$state/job.json}" "${profile_base:=$repo/nono/omp.json}"
  declare -f job_preflight >/dev/null 2>&1 || job_preflight() { :; }
  declare -f job_setup >/dev/null 2>&1 || job_setup() { :; }
  declare -f job_postrun >/dev/null 2>&1 || job_postrun() { :; }
  case "${1:-run}" in
    run) agent_run ;;
    report) agent_report ;;
    # The generated profile only, for people to read and to compare with the
    # installed one. The same jq call that agent_run gives the sandbox, and
    # no job starts.
    profile) job_profile ;;
    *) echo "usage: mise run $job_name [run|report${usage_extra:-}]" >&2; exit 2 ;;
  esac
}
