import { homedir } from "node:os";
import path from "node:path";
import type { PluginServerContext } from "@getpaseo/plugin/server";
import { fileRepairPlan } from "./server/file-repair-plan";

const stateDir = path.join(
  homedir(),
  ".local",
  "state",
  "agent-jobs",
  "ha-monitor",
);

export default function contribute(server: PluginServerContext) {
  const unhook = server.addHook("agent.turn.after", async ({ agent }) => {
    try {
      await fileRepairPlan(agent, stateDir);
    } catch (error) {
      console.error(
        `paseo-ha-monitor: ${error instanceof Error ? error.message : String(error)}`,
      );
    }
  });
  return () => unhook();
}
