# session-naming

One naming rule for your AI chats and coding sessions, so the list stays readable:

```
[Code] Login rate limiter
[Design] Pricing page
[System] Backup script
```

In each app, the rule and its list of domains live in **one place**. In Claude Code and Antigravity, a small hook also points the agent to it once per session.

| | Claude app (chat) | Claude Code | Antigravity |
| - | - | - | - |
| Rule lives in | Your instructions in Settings | `~/.claude/CLAUDE.md` | `~/.gemini/config/rules/session-naming.md` |
| Who renames | Claude | You, with the `/rename` line Claude gives you | The agent |
| Reminder hook | None | Yes | Yes |
| Setup | Paste one paragraph | Installer for Windows, macOS, Linux | Installer for Windows, manual steps for macOS and Linux |

Each app keeps its own copy of the rule. If you use more than one, change your domains in each.

**Chat drifted to another topic?** Say "retitle". The agent names it again, or in Claude Code gives you a fresh `/rename` line. The rule also tells the agent to keep client, company and private project names out of titles. It's an instruction, not a filter, so check titles that matter.

**Already installed?** The installers never overwrite your rule, so copy the new lines into it yourself.

## Claude app

Copy the text in [claude-app/instructions.md](claude-app/instructions.md), swap in your own domains, and add it to your instructions for Claude in Settings. It applies to new chats. Claude can only rename a chat where the app gives it a rename tool, and it may ask you to approve the new title. Otherwise it gives you the title to paste.

## Antigravity

See [antigravity/README.md](antigravity/README.md).

## Claude Code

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

### What it changes

Everything is in `~/.claude`, or in `CLAUDE_CONFIG_DIR` if you set it.

| File | Change |
| - | - |
| `CLAUDE.md` | Adds a section between `session-naming:begin` and `session-naming:end` markers |
| `settings.json` | Adds one `UserPromptSubmit` hook and keeps your other hooks |
| `hooks/session-naming.*` | The hook script |

`CLAUDE.md` and `settings.json` are backed up before they change. If `settings.json` isn't valid JSON, the installer stops without changing anything. Running it again is safe: it leaves your edited section alone.

**To change your domains later**, edit the section in `CLAUDE.md`. The hook has no copy of the list.

### Rename your old sessions

`bulk-rename.mjs` gives old Claude Code sessions a `[Domain] Topic` name, using the domains in your `CLAUDE.md`. It needs Node 18 or later and about 385 MB for the Agent SDK, which you can delete afterwards.

```sh
cd claude-code
npm install
node bulk-rename.mjs suggest --named
node bulk-rename.mjs apply
```

On Windows, use `npm.cmd` if PowerShell blocks `npm`.

- `suggest` renames nothing. It prints the new titles and saves them to a file where you can edit them, or empty one to skip that session. Without `--named`, it covers only sessions that have no name at all.
- `apply` renames them. Sessions active in the last 10 minutes are skipped.
- `undo` puts the old names back, until you run `suggest` again. A session that had no name can't go back to having none.

`suggest` sends the current name and the first and last prompt of each session to Claude Haiku through your own Claude Code login, and counts toward your usage. If you delete the line about client and project names from the rule in `CLAUDE.md`, titles keep project names.

The names are saved in Claude Code's own session files on your computer. Chats and cloud sessions aren't covered. We haven't confirmed that the Claude desktop app's sidebar picks up the new names: after a run on Windows, it still listed some sessions without a tag.

### Why doesn't Claude Code rename the session by itself?

A hook can set a title (`sessionTitle`), but it runs before Claude has read your prompt, so a small script can't judge the topic. We found no documented way for Claude to rename its own session mid-chat. So Claude writes the `/rename` line and you run it. See the [hooks reference](https://code.claude.com/docs/en/hooks).

A heavier hook can do it, by asking a second model for a title in the background. If you want that, see [claude-rename](https://github.com/sathwick-p/claude-rename), which came first. This repo stays with a plain reminder: no extra model calls, and you see the title before it's set.

The hook sends nothing over the network. It keeps one empty file per session in your temp folder and clears those older than 30 days.

### Uninstall

1. Delete the marked section from `CLAUDE.md`.
2. Remove the hook entry that mentions `session-naming` from `settings.json`.
3. Delete `hooks/session-naming.ps1` or `hooks/session-naming.py`.

## Tested

- **Claude app:** Claude renamed a real chat with a rule like this one.
- **Antigravity on Windows:** in use by the maintainer, and renaming works.
- **Claude Code on Windows, PowerShell 5.1:** an earlier version of `install.ps1` passed; this one, with `-Domains`, hasn't been run there yet.
- **Linux:** the Claude Code and Antigravity installers, including a second run, existing settings and invalid JSON.
- **Bulk rename on Windows:** `suggest` and `apply` renamed 15 real sessions. `undo` is tested on Linux with made-up sessions only.
- **macOS:** u/ariello31 on Reddit ran the Antigravity shell script with mock input, and it worked. A full rename and the Claude Code installer are not tested there. Reports are welcome.

## License

[MIT](LICENSE)
