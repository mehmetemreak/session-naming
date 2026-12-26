# session-naming

One naming rule for your AI coding sessions, so the session list stays readable:

```
[Code] Login rate limiter
[Design] Pricing page
[System] Backup script
```

The rule and its list of domains live in **one file**. A small hook points the agent to it once per session.

| | Claude Code | Antigravity |
| - | - | - |
| Rule lives in | `~/.claude/CLAUDE.md` | `~/.gemini/config/rules/session-naming.md` |
| Who renames | You, with the `/rename` line Claude gives you | The agent, when it follows the rule |
| Installer | Windows, macOS, Linux | Windows (manual steps for macOS and Linux) |
| Guide | This page | [antigravity/README.md](antigravity/README.md) |

The rest of this page covers Claude Code.

## Install (Claude Code)

Download or clone this repo, read the script, then run it with your own domains.

Windows (PowerShell 5.1 or later, not as administrator):

```powershell
powershell -ExecutionPolicy Bypass -File .\claude-code\install.ps1 -Domains "Work,Code,Life"
```

macOS and Linux (needs `python3`):

```sh
python3 claude-code/install.py --domains "Work,Code,Life"
```

Leave the option out to get `Work, Design, Code, System, Life`. You should see two `PASS` lines. Then start a new session.

## What it changes

Everything is in `~/.claude`, or in `CLAUDE_CONFIG_DIR` if you set it.

| File | Change |
| - | - |
| `CLAUDE.md` | Adds a section between `session-naming:begin` and `session-naming:end` markers |
| `settings.json` | Adds one `UserPromptSubmit` hook and keeps your other hooks |
| `hooks/session-naming.*` | The hook script |

`CLAUDE.md` and `settings.json` are backed up before they change. If `settings.json` isn't valid JSON, the installer stops without changing anything. Running it again is safe: it leaves your edited section alone.

**To change your domains later**, edit the section in `CLAUDE.md`. The hook has no copy of the list.

## Why doesn't it rename the session by itself?

A hook can set a title (`sessionTitle`), but it runs before Claude has read your prompt, so a small script can't judge the topic. We found no documented way for Claude to rename its own session mid-chat. So Claude writes the `/rename` line and you run it. See the [hooks reference](https://code.claude.com/docs/en/hooks).

The hook sends nothing over the network. It keeps one empty file per session in your temp folder and clears those older than 30 days.

## Uninstall

1. Delete the marked section from `CLAUDE.md`.
2. Remove the hook entry that mentions `session-naming` from `settings.json`.
3. Delete `hooks/session-naming.ps1` or `hooks/session-naming.py`.

## Tested

- **Windows, PowerShell 5.1:** an earlier version of `install.ps1` passed; this one, with `-Domains`, hasn't been run there yet.
- **Linux:** both installers, including a second run, existing settings and invalid JSON.
- **macOS:** not tested. Reports are welcome.

## License

[MIT](LICENSE)
