#!/usr/bin/env python3
"""Installs one session naming rule + a once-per-session reminder hook for Claude Code.

macOS and Linux (Windows: install.ps1). Safe to run again.
Touches CLAUDE.md and settings.json (each backed up first) and hooks/session-naming.py
"""
import argparse, json, os, re, shutil, subprocess, sys, tempfile, time, uuid
from pathlib import Path

BEGIN, END = "<!-- session-naming:begin -->", "<!-- session-naming:end -->"
RULE = BEGIN + """
## Session naming

Name sessions `[Domain] Topic`, with a topic of 2-5 words. This section is the only source for the tags.

Canonical domains: @TAGS@

- Pick the closest canonical domain. If none fits, use a concise temporary tag for this session only and flag it in one line.
- Never edit this file to add or change a tag without my explicit approval.
- You cannot rename the session yourself. On turn 1, give me the exact line to run, in one sentence: `/rename [Domain] Topic`
- Never put client, company or private project names in titles.
- When I say "retitle", give me a fresh `/rename` line based on where the session is now, in the same format.
""" + END

HOOK = r'''# UserPromptSubmit hook: one naming reminder per session. The tags live in CLAUDE.md, not here.
import json, os, re, sys, tempfile, time
try:
    data = json.loads(sys.stdin.buffer.read().decode("utf-8", "replace"))
    sid = str(data.get("session_id", ""))
    if not re.fullmatch(r"[A-Za-z0-9_-]+", sid):
        sys.exit(0)
    folder = os.path.join(tempfile.gettempdir(), "claude-session-naming-%d" % os.getuid())
    os.makedirs(folder, mode=0o700, exist_ok=True)
    try:
        os.close(os.open(os.path.join(folder, sid), os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600))
    except FileExistsError:
        sys.exit(0)
    for entry in os.scandir(folder):
        if entry.stat().st_mtime < time.time() - 30 * 86400:
            os.remove(entry.path)
    if not data.get("session_title"):  # skip sessions that already have a name
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "UserPromptSubmit",
            "additionalContext": "This session has no name yet. Follow the \"Session naming\" section of the "
            "global CLAUDE.md: in one sentence, suggest the exact `/rename [Domain] Topic` line for this "
            "session, then answer the prompt as usual."}}))
except Exception:
    pass  # a naming reminder must never get in the way of a prompt
'''

def main():
    p = argparse.ArgumentParser(description="Session naming rule + reminder hook for Claude Code")
    p.add_argument("--domains", default="Work,Design,Code,System,Life")
    tags = [t.strip() for t in p.parse_args().domains.split(",") if t.strip()]
    if not tags or any(not re.fullmatch(r"[\w-]+", t) for t in tags):
        sys.exit("STOP: --domains needs single words separated by commas. Nothing was changed.")

    root = Path(os.environ.get("CLAUDE_CONFIG_DIR") or Path.home() / ".claude").resolve()
    md, settings_path, hook = root / "CLAUDE.md", root / "settings.json", root / "hooks" / "session-naming.py"

    # read and validate everything before writing anything
    settings = {}
    if settings_path.exists() and settings_path.read_text("utf-8").strip():
        try:
            settings = json.loads(settings_path.read_text("utf-8"))
        except ValueError:
            sys.exit("STOP: settings.json is not valid JSON. Nothing was changed.")
    text = md.read_text("utf-8") if md.exists() else ""
    pattern = re.compile(re.escape(BEGIN) + ".*?" + re.escape(END), re.S)
    rule = RULE.replace("@TAGS@", ", ".join("`[%s]`" % t for t in tags))
    has_rule = bool(pattern.search(text))
    groups = settings.setdefault("hooks", {}).setdefault("UserPromptSubmit", [])
    def ours():
        return [h for g in groups for h in g.get("hooks", []) if str(hook) in h.get("args", [])]
    has_hook = bool(ours())

    # back up, then write
    hook.parent.mkdir(parents=True, exist_ok=True)
    stamp = time.strftime("%Y%m%d-%H%M%S")
    def write(path, content):
        if path.exists():
            shutil.copy2(path, "%s.%s.bak" % (path, stamp))
        path.write_text(content, "utf-8")
    if has_rule:
        print("CLAUDE.md already has the session naming section: left as it is.")
    else:
        write(md, (text.rstrip() + "\n\n" if text.strip() else "") + rule + "\n")
    hook.write_text(HOOK, "utf-8")
    if not has_hook:
        groups.append({"hooks": [{"type": "command", "command": "python3", "args": [str(hook)], "timeout": 10}]})
        write(settings_path, json.dumps(settings, indent=2, ensure_ascii=False) + "\n")

    # synthetic test, run as settings.json registers it
    entry = ours()[0]
    sid = "synthetic-" + str(uuid.uuid4())
    payload = json.dumps({"session_id": sid, "hook_event_name": "UserPromptSubmit", "prompt": "test"})
    def run():
        return subprocess.run([entry["command"], *entry["args"]], input=payload, text=True, capture_output=True).stdout.strip()
    first, second = run(), run()
    state = Path(tempfile.gettempdir()) / ("claude-session-naming-%d" % os.getuid()) / sid
    if state.exists():
        state.unlink()
    ok1, ok2 = "additionalContext" in first, not second
    print("first run emits context:", "PASS" if ok1 else "FAIL")
    print("second run is silent:   ", "PASS" if ok2 else "FAIL")
    if re.search(r"\[Domain\]|session (naming|name|title)", pattern.sub("", text), re.I):
        print("NOTE: CLAUDE.md also mentions session naming outside the new section. Remove the old rule so there is one source.")
    print("Files are in %s (backups end in .%s.bak)" % (root, stamp))
    sys.exit(0 if ok1 and ok2 else 1)

if __name__ == "__main__":
    main()
