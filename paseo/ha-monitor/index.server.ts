import { homedir } from "node:os";
import path from "node:path";
import type { PluginServerContext } from "@getpaseo/plugin/server";
import { fileRepairPlan } from "./server/file-repair-plan";
import { notifyHaRun } from "./server/notify-ha-run";

const stateDir = path.join(
  homedir(),
  ".local",
  "state",
  "agent-jobs",
  "ha-monitor",
);

export default function contribute(server: PluginServerContext) {
  const unhook = server.addHook("agent.turn.after", async ({ agent, turnId, outcome }, context) => {
    try {
      if (agent.provider === "omp-ha-monitor") {
        await fileRepairPlan(agent, stateDir);
      } else {
        await notifyHaRun(server, context, agent, turnId, outcome);
      }
    } catch (error) {
      console.error(
        `paseo-ha-monitor: ${error instanceof Error ? error.message : String(error)}`,
      );
    }
  });
  return () => unhook();
}
