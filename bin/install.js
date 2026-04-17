#!/usr/bin/env node
/**
 * Installs Stop-hook scripts and merges Cursor + Claude Code hook configs.
 * Does not remove unrelated hooks — only adds/replaces cursor-agent-notify entries.
 */

const fs = require("fs");
const path = require("path");
const os = require("os");
const { spawnSync } = require("child_process");

const ROOT = path.join(__dirname, "..");
const SCRIPT_SRC = path.join(ROOT, "scripts", "on-agent-stop.sh");
const CONFIG_SRC = path.join(ROOT, "scripts", "config.sh");

const home = os.homedir();
const cursorDir = path.join(home, ".cursor");
const cursorHooksFile = path.join(cursorDir, "hooks.json");
const cursorHooksBinDir = path.join(cursorDir, "hooks");
const cursorScriptDest = path.join(cursorHooksBinDir, "on-agent-stop.sh");

const claudeHooksDir = path.join(home, ".claude", "hooks");
const claudeHooksFile = path.join(claudeHooksDir, "hooks.json");
const claudeScriptDest = path.join(claudeHooksDir, "on-agent-stop.sh");

const userConfigDir = path.join(home, ".config", "cursor-agent-notify");
const userConfigFile = path.join(userConfigDir, "config.sh");

const MARKER = "cursor-agent-notify";

function fileExists(p) {
  try {
    fs.accessSync(p);
    return true;
  } catch {
    return false;
  }
}

function readJson(p) {
  if (!fileExists(p)) return null;
  try {
    const raw = fs.readFileSync(p, "utf8");
    return JSON.parse(raw);
  } catch (e) {
    console.error(`Failed to parse JSON: ${p}`, e.message);
    process.exit(1);
  }
}

function writeJson(p, obj) {
  fs.mkdirSync(path.dirname(p), { recursive: true });
  fs.writeFileSync(p, `${JSON.stringify(obj, null, 2)}\n`, "utf8");
}

function chmodX(p) {
  try {
    const st = fs.statSync(p);
    fs.chmodSync(p, st.mode | 0o111);
  } catch {
    /* ignore */
  }
}

function copyFile(src, dest) {
  fs.mkdirSync(path.dirname(dest), { recursive: true });
  fs.copyFileSync(src, dest);
  chmodX(dest);
}

function ensureTerminalNotifier() {
  const which = spawnSync("which", ["terminal-notifier"], { encoding: "utf8" });
  if (which.status === 0 && which.stdout.trim()) {
    console.log("Found terminal-notifier:", which.stdout.trim());
    return;
  }
  console.log("terminal-notifier not found. Install for best notifications:");
  console.log("  brew install terminal-notifier");
  const brew = spawnSync("which", ["brew"], { encoding: "utf8" });
  if (brew.status !== 0 || !brew.stdout.trim()) {
    return;
  }
  console.log("Attempting: brew install terminal-notifier …");
  const r = spawnSync("brew", ["install", "terminal-notifier"], {
    stdio: "inherit",
  });
  if (r.status !== 0) {
    console.warn("brew install failed; notifications will fall back to osascript.");
  }
}

function isOurCursorStopEntry(entry) {
  const cmd = entry && entry.command;
  if (typeof cmd !== "string") return false;
  return cmd.includes("on-agent-stop.sh");
}

function mergeCursorHooks() {
  let data = readJson(cursorHooksFile) || { version: 1, hooks: {} };
  if (typeof data.version !== "number") data.version = 1;
  if (!data.hooks || typeof data.hooks !== "object") data.hooks = {};

  const prev = Array.isArray(data.hooks.stop) ? data.hooks.stop : [];
  const filtered = prev.filter((e) => !isOurCursorStopEntry(e));

  filtered.push({ command: "./hooks/on-agent-stop.sh" });
  data.hooks.stop = filtered;

  writeJson(cursorHooksFile, data);
  console.log("Merged:", cursorHooksFile);
}

function isOurClaudeStopBlock(block) {
  const desc = block && block.description;
  if (typeof desc === "string" && desc.includes(MARKER)) return true;
  const hooks = block && block.hooks;
  if (!Array.isArray(hooks)) return false;
  return hooks.some((h) => {
    const c = h && h.command;
    return typeof c === "string" && c.includes("on-agent-stop.sh");
  });
}

function mergeClaudeHooks(absScriptPath) {
  let data = readJson(claudeHooksFile);
  if (!data) {
    data = {
      $schema: "https://json.schemastore.org/claude-code-settings.json",
      hooks: {},
    };
  }
  if (!data.hooks || typeof data.hooks !== "object") data.hooks = {};

  const prev = Array.isArray(data.hooks.Stop) ? data.hooks.Stop : [];
  const filtered = prev.filter((b) => !isOurClaudeStopBlock(b));

  const command = `bash ${JSON.stringify(absScriptPath)}`;
  filtered.push({
    matcher: "*",
    hooks: [
      {
        type: "command",
        command,
      },
    ],
    description: `${MARKER}: macOS notification when the agent stops (completed)`,
  });

  data.hooks.Stop = filtered;
  writeJson(claudeHooksFile, data);
  console.log("Merged:", claudeHooksFile);
}

function main() {
  if (!fileExists(SCRIPT_SRC)) {
    console.error("Missing script:", SCRIPT_SRC);
    process.exit(1);
  }

  const hasCursor = fileExists(cursorDir);
  const hasClaude = fileExists(path.join(home, ".claude"));

  if (!hasCursor && !hasClaude) {
    console.error(
      "Neither ~/.cursor nor ~/.claude found. Install Cursor and/or Claude Code first.",
    );
    process.exit(1);
  }

  ensureTerminalNotifier();

  fs.mkdirSync(userConfigDir, { recursive: true });
  if (!fileExists(userConfigFile)) {
    copyFile(CONFIG_SRC, userConfigFile);
    console.log("Created:", userConfigFile);
  } else {
    console.log("Keep existing:", userConfigFile);
  }

  if (hasCursor) {
    copyFile(SCRIPT_SRC, cursorScriptDest);
    mergeCursorHooks();
  }

  if (hasClaude) {
    copyFile(SCRIPT_SRC, claudeScriptDest);
    mergeClaudeHooks(claudeScriptDest);
  }

  console.log("");
  console.log("Done. Edit messages anytime:");
  console.log(`  ${userConfigFile}`);
  console.log("");
  console.log("Restart Cursor / Claude Code so hook changes are picked up.");
}

main();
