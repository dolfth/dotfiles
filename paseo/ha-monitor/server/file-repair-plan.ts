import { execFile } from "node:child_process";
import {
  copyFile,
  mkdtemp,
  mkdir,
  readFile,
  rename,
  rm,
  unlink,
  writeFile,
} from "node:fs/promises";
import { homedir } from "node:os";
import path from "node:path";
import { promisify } from "node:util";

const execFileAsync = promisify(execFile);
const monitorProvider = "omp-ha-monitor";
const monitorRepo = path.join(homedir(), "code", "homeassistant");

type PlanItem = { title: string; notes: string };

function parsePlan(text: string): PlanItem[] {
  const value: unknown = JSON.parse(text);
  if (!Array.isArray(value) || value.length > 10) {
    throw new Error("repair plan must be an array of at most 10 items");
  }

  return value.map((item, index) => {
    if (typeof item !== "object" || item === null) {
      throw new Error(`repair plan item ${index} is not an object`);
    }
    const { title, notes } = item as Record<string, unknown>;
    if (typeof title !== "string" || !/^ha: .+/.test(title)) {
      throw new Error(`repair plan item ${index} needs an 'ha: ' title`);
    }
    if (typeof notes !== "string" || notes.length === 0) {
      throw new Error(`repair plan item ${index} needs notes`);
    }
    return { title, notes };
  });
}

async function moveFile(source: string, destination: string): Promise<void> {
  try {
    await rename(source, destination);
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code !== "EXDEV") {
      throw error;
    }
    await copyFile(source, destination);
    await unlink(source);
  }
}

export async function fileRepairPlan(
  agent: { provider: string; cwd: string },
  dataDir: string,
): Promise<void> {
  if (agent.provider !== monitorProvider || path.resolve(agent.cwd) !== monitorRepo) {
    return;
  }
  await mkdir(dataDir, { recursive: true });

  const planPath = path.join(monitorRepo, "repair-plan.json");
  let text: string;
  try {
    text = await readFile(planPath, "utf8");
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code === "ENOENT") {
      return;
    }
    throw error;
  }

  const items = parsePlan(text);
  const pendingPath = path.join(monitorRepo, ".repair-plan.json.filing");
  await rename(planPath, pendingPath);
  let filed = false;

  try {
    if (items.length > 0) {
      const submitDir = await mkdtemp(path.join(dataDir, "submit-"));
      try {
        const submitPath = path.join(submitDir, "plan.json");
        const submit = items.map(({ title, notes }) => ({
          title,
          notes,
          project: monitorRepo,
          thread: "repair",
        }));
        await writeFile(submitPath, JSON.stringify(submit, null, 2));
        await execFileAsync("tsk", ["add", "--file", submitPath], {
          timeout: 30000,
        });
        filed = true;
      } finally {
        await rm(submitDir, { recursive: true, force: true });
      }
    }
    await moveFile(pendingPath, path.join(dataDir, "plan-filed.json"));
  } catch (error) {
    if (!filed) {
      await moveFile(pendingPath, planPath);
    }
    throw error;
  }
}
