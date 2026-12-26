# Paseo Home Assistant jobs

The `omp-ha-monitor` provider files validated `repair-plan.json` files from
the monitor into the Home Assistant repair board with `tsk add`. The agent
cannot access `~/.tsk`.

The `omp-ha-repair` and `omp-ha-update` providers send their final reports to
ntfy from this plugin. The plugin runs outside the agent sandbox and reads the
shared ntfy topic from `~/.local/state/agent-jobs/ntfy_topic`. If ntfy is
unavailable, it sends a Paseo notification instead.

Requires Paseo 0.22.3 and macOS. The plugin reads the Home Assistant repo and
writes filed plans under `~/.local/state/agent-jobs/ha-monitor`. Monitor
reports remain in the Paseo agent timeline.
