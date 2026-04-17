#!/bin/bash
# Stop hook: macOS notification when agent run completes (Cursor + Claude Code).
# Optional config: ~/.config/cursor-agent-notify/config.sh

CONFIG_FILE="${HOME}/.config/cursor-agent-notify/config.sh"
if [[ -f "$CONFIG_FILE" ]]; then
  # shellcheck source=/dev/null
  source "$CONFIG_FILE"
fi

: "${NOTIFICATION_TITLE:=Agent}"
: "${CURSOR_APP_ICON:=/Applications/Cursor.app/Contents/Resources/Cursor.icns}"
: "${OPEN_URL:=cursor://anysphere.cursor-deeplink/glass}"
: "${CURSOR_BUNDLE_ID:=com.todesktop.230313mzl4w4u92}"
: "${LOG_FILE:=/tmp/cursor-agent-notify.log}"

# Defaults if config omitted or arrays empty
if [[ ${#MESSAGES_WITH_QUERY[@]} -eq 0 ]]; then
  MESSAGES_WITH_QUERY=(
    'Done! "__QUERY__" is ready to review'
    'Finished "__QUERY__" — take a look'
    '"__QUERY__" is all set'
    'Wrapped up "__QUERY__" for you'
    '"__QUERY__" — done and dusted'
  )
fi
if [[ ${#MESSAGES_WITHOUT_QUERY[@]} -eq 0 ]]; then
  MESSAGES_WITHOUT_QUERY=(
    'All done! Come take a look'
    'Finished! Ready for your review'
    'Task complete — over to you'
    'Done! Check it out'
    'All wrapped up'
  )
fi

INPUT=$(cat /dev/stdin 2>/dev/null || echo "{}")

# Skip when status is present and not completed (cancel / stop)
STATUS=$(echo "$INPUT" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('status') or '')" 2>/dev/null || echo "")
if [[ -n "$STATUS" && "$STATUS" != "completed" ]]; then
  exit 0
fi

TRANSCRIPT=$(echo "$INPUT" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('transcript_path') or '')" 2>/dev/null || echo "")

LAST_QUERY=""
if [[ -n "$TRANSCRIPT" && -f "$TRANSCRIPT" ]]; then
  LAST_QUERY=$(python3 - "$TRANSCRIPT" <<'PYEOF'
import sys, json, re

path = sys.argv[1]

def looks_like_query(text: str) -> bool:
    if len(text) > 200:
        return False
    if re.search(r"(\w+@\w+|[A-Z]{2,3} \d{4}:|PDT \d{4}:|EST \d{4}:|UTC \d{4}:|✗|❯|\$ |% )", text):
        return False
    lines = text.strip().splitlines()
    if len(lines) > 3:
        return False
    return True

last_query = ""
with open(path, encoding="utf-8", errors="replace") as f:
    for line in f:
        try:
            entry = json.loads(line)
            if entry.get("role") == "user":
                for block in entry.get("message", {}).get("content", []):
                    text = block.get("text", "")
                    m = re.search(r"<user_query>\s*(.*?)\s*</user_query>", text, re.DOTALL)
                    if m:
                        q = m.group(1).strip()
                        if q and looks_like_query(q):
                            last_query = q
        except Exception:
            pass

if len(last_query) > 40:
    last_query = last_query[:40] + "…"
print(last_query)
PYEOF
  ) || true
fi

LAST_QUERY_SAFE="${LAST_QUERY//\"/′}"

pick_message() {
  if [[ -n "$LAST_QUERY_SAFE" ]]; then
    local arr=("${MESSAGES_WITH_QUERY[@]}")
    local idx=$((RANDOM % ${#arr[@]}))
    local raw="${arr[$idx]}"
    echo "${raw//__QUERY__/${LAST_QUERY_SAFE}}"
  else
    local arr2=("${MESSAGES_WITHOUT_QUERY[@]}")
    local idx2=$((RANDOM % ${#arr2[@]}))
    echo "${arr2[$idx2]}"
  fi
}

MESSAGE="$(pick_message)"

notify_osascript() {
  export _CAN_MSG="$MESSAGE"
  export _CAN_TITLE="$NOTIFICATION_TITLE"
  python3 -c 'import os, subprocess, json
msg = os.environ["_CAN_MSG"]
title = os.environ["_CAN_TITLE"]
subprocess.run(
    ["osascript", "-e", "display notification " + json.dumps(msg) + " with title " + json.dumps(title) + " sound name \"Glass\""],
    check=False,
)'
}

NOTIFIER=$(command -v terminal-notifier 2>/dev/null || true)

if [[ -n "$NOTIFIER" ]]; then
  TN_ARGS=(
    "$NOTIFIER"
    -message "$MESSAGE"
    -title "$NOTIFICATION_TITLE"
    -sound Glass
  )
  if [[ -n "${CURSOR_APP_ICON:-}" && -f "$CURSOR_APP_ICON" ]]; then
    TN_ARGS+=(-appIcon "$CURSOR_APP_ICON")
  fi
  if [[ -n "${OPEN_URL:-}" ]]; then
    TN_ARGS+=(-open "$OPEN_URL")
  fi
  if [[ -n "${CURSOR_BUNDLE_ID:-}" && -d "/Applications/Cursor.app" ]]; then
    TN_ARGS+=(-activate "$CURSOR_BUNDLE_ID")
  fi
  if ! "${TN_ARGS[@]}" 2>/dev/null; then
    notify_osascript || true
  fi
else
  notify_osascript || true
fi

if [[ -n "${LOG_FILE:-}" ]]; then
  echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") $MESSAGE" >>"$LOG_FILE" 2>/dev/null || true
fi

exit 0
