import { readFile } from "node:fs/promises";
import { homedir } from "node:os";
import path from "node:path";
import { execCommand } from "@getpaseo/plugin/server";
import type {
  PluginHookAgent,
  PluginHookContext,
  PluginServerContext,
  PluginTurnOutcome,
} from "@getpaseo/plugin/server";

const repo = path.join(homedir(), "code", "homeassistant");
const topicPath = path.join(
  homedir(),
  ".local",
  "state",
  "agent-jobs",
  "ntfy_topic",
);

const jobs = {
  "omp-ha-repair": {
    name: "ha-repair",
    quiet: "No tasks.",
    draft: "repair-report-draft.md",
  },
  "omp-ha-update": {
    name: "ha-update",
    quiet: "No updates needed.",
    draft: "update-report-draft.md",
  },
} as const;

type JobProvider = keyof typeof jobs;

async function readDraft(name: string): Promise<string> {
  try {
    return (await readFile(path.join(repo, name), "utf8")).trim();
  } catch {
    return "";
  }
}

async function finalReport(
  context: PluginHookContext,
  agent: PluginHookAgent,
  turnId: string | null,
): Promise<string> {
  if (!turnId) {
    return "";
  }
  const page = await context.paseo.agents.ref(agent.id).timeline.refetch({
    direction: "tail",
    limit: 1,
    wholeTurns: true,
  });
  for (let index = page.entries.length - 1; index >= 0; index -= 1) {
    const entry = page.entries[index];
    if (entry.turnId === turnId && entry.item.type === "assistant_message") {
      return entry.item.text;
    }
  }
  return "";
}

async function sendNotification(
  server: PluginServerContext,
  agent: PluginHookAgent,
  title: string,
  body: string,
  priority: number,
  key: string,
): Promise<void> {
  const text = body.slice(0, 3900);
  try {
    const topic = (await readFile(topicPath, "utf8")).trim();
    if (!topic) {
      throw new Error("missing ntfy topic");
    }
    await execCommand(
      "curl",
      [
        "-fsS",
        "-H",
        `Title: ${title}`,
        "-H",
        `Priority: ${priority}`,
        "-H",
        "Markdown: yes",
        "--data-raw",
        text,
        `https://ntfy.sh/${topic}`,
      ],
      { timeout: 30000 },
    );
    return;
  } catch {
    await server.notifications.send({
      title,
      body: text,
      key,
      open: { type: "agent", agentId: agent.id },
    });
  }
}

export async function notifyHaRun(
  server: PluginServerContext,
  context: PluginHookContext,
  agent: PluginHookAgent,
  turnId: string | null,
  outcome: PluginTurnOutcome,
): Promise<void> {
  const job = jobs[agent.provider as JobProvider];
  if (!job || path.resolve(agent.cwd) !== repo) {
    return;
  }

  const draft = await readDraft(job.draft);
  let title: string = job.name;
  let priority = 3;
  let run = "finished";
  let report = "";

  if (outcome.kind === "completed") {
    report = await finalReport(context, agent, turnId);
    if (!report.trim()) {
      title = `${job.name}: needs attention`;
      priority = 4;
      run = "finished without a final report";
      report = draft
        ? `**Agent's draft (unfinished):**\n${draft}`
        : "No final report or draft.";
    } else if (report.trim() === job.quiet) {
      return;
    }
  } else {
    title = `${job.name}: needs attention`;
    priority = 4;
    run =
      outcome.kind === "failed"
        ? `failed: ${outcome.error.message}`
        : `canceled: ${outcome.reason}`;
    report = draft
      ? `**Agent's draft (unfinished):**\n${draft}`
      : "No final report or draft.";
  }

  await sendNotification(
    server,
    agent,
    title,
    `**Run:** ${run}\n\n${report}`,
    priority,
    `${agent.id}:${turnId ?? "no-turn"}`,
  );
}
