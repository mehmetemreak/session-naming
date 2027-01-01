# Antigravity Session Naming (`[Domain] Topic`)

One-shot conversation naming for Google Antigravity, with a single source of truth. The hook fires reliably; the renaming itself is up to the model, which can still skip it.

- **One rule file** (`session-naming.md`) holds your canonical `[Domain]` list.
- **One `PreInvocation` hook** (`auto-rename-nudge.ps1` / `.sh`) fires once on the first turn of each conversation and points the model at `session-naming.md`. It does **not** duplicate your tag list.

## Can Antigravity rename a conversation automatically?

**Yes, with one caveat:**

- **Via the agent (supported):** The model can rename the current conversation automatically by calling the local `ConversationService/UpdateConversation` endpoint described in Antigravity's built-in `conversations` skill (`builtin/skills/conversations/SKILL.md`).
- **Directly from a hook script (not reliable):** In our testing on Windows, `ANTIGRAVITY_LS_ADDRESS` and `ANTIGRAVITY_CSRF_TOKEN` were **not** passed into `PreInvocation` hook subprocesses, so the hook cannot check or rename the title itself. Instead, it injects a single turn-1 `systemMessage` instructing the agent to rename the conversation using `session-naming.md`. A Reddit user (u/ariello31) found the same two variables missing in the macOS CLI, in both `SessionStart` and `PreInvocation`.

**Docs checked:**
- Official Antigravity Hooks docs: https://antigravity.google/docs/hooks
- Official Antigravity Rules docs: https://antigravity.google/docs/rules
- Local built-in skill for `ConversationService/UpdateConversation`: shipped with Antigravity at `builtin/skills/conversations/SKILL.md` (we could not confirm a standalone public REST API reference page for `ConversationService` on `antigravity.google`).

## What files it changes

Using the default installer paths on Windows:

| Target Path | Action |
| :--- | :--- |
| `~/.gemini/config/rules/session-naming.md` | Created on first install with your chosen domain tags. Never overwritten if it already exists. |
| `~/.gemini/antigravity/scratch/agy-hooks/auto-rename-nudge.ps1` | Copied here (outside `~/.gemini/config/hooks/`). Backed up before updating if content differs. |
| `~/.gemini/config/hooks.json` | Creates or merges the `auto-rename-nudge` `PreInvocation` entry. Existing keys are preserved. Backed up (`.bak.<timestamp>`) before modification. Aborts with no changes if existing JSON cannot be parsed. |

At runtime, the hook writes a tiny one-shot marker at `<artifactDirectoryPath>/scratch/.rename_hook_state.json` so it only nudges once per conversation.

## Install (Windows PowerShell)

Interactive (prompts for domains; default: `Work, Design, Code, System, Life`):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

Non-interactive with custom domains:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -Domains "Work,Design,Code,System,Life" -NonInteractive
```

Custom target directories:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -ConfigDir "C:\path\to\config" -ScriptsDir "C:\path\to\scripts"
```

### macOS / Linux (manual)

`hooks/auto-rename-nudge.sh` is included as a POSIX equivalent (requires `jq`). Copy it to a writable scripts directory, `chmod +x` it, copy `rules/session-naming.md` into `~/.gemini/config/rules/` (replacing `{{DOMAINS}}` with your tags), and merge an entry into `~/.gemini/config/hooks.json` pointing to `auto-rename-nudge.sh`. The script has passed synthetic tests on macOS (by u/ariello31, with `/bin/sh` and `jq`) and Linux.

## Change domains

Edit only one file:

```text
~/.gemini/config/rules/session-naming.md
```

Do not edit `auto-rename-nudge.ps1` or `hooks.json` — the hook reads no domain list.

## Uninstall

1. Remove the `"auto-rename-nudge"` key from `~/.gemini/config/hooks.json` (or delete `hooks.json` if it was the only entry).
2. Delete `~/.gemini/config/rules/session-naming.md`.
3. Delete `~/.gemini/antigravity/scratch/agy-hooks/auto-rename-nudge.ps1`.
4. Optionally delete any `.bak.*` backup files created by the installer.

## Compatibility & Testing

- **Tested:** Windows (PowerShell 5.1) in an isolated temporary directory — fresh install, second run (idempotent), existing `hooks.json` preserved with backup, existing edited `session-naming.md` preserved, unparseable `hooks.json` aborted with zero changes, and hook runtime payload behavior.
- **Also run on Linux, outside Antigravity:** the installer under PowerShell 7 and both hook scripts, with synthetic input.
- **macOS:** u/ariello31 ran the shell script on its own with mock input, and it worked. Thank you.
- **Not tested:** a full rename inside Antigravity on macOS or Linux.
