# Paseo HA monitor

Files validated `repair-plan.json` files from the `omp-ha-monitor` provider
into the Home Assistant repair board with `tsk add`. The agent cannot access
`~/.tsk`.

Requires Paseo 0.22.3 and macOS. The plugin reads the Home Assistant repo and
writes filed plans under `~/.local/state/agent-jobs/ha-monitor`. It does not
send notifications. Use the Paseo agent timeline for reports.
