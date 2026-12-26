---
trigger: always_on
---

# Session Naming

- Name new conversations using `[Domain] Topic` via the built-in `conversations` skill (`ConversationService/UpdateConversation`), using only the canonical tags: {{DOMAINS}}.
- If none of the canonical tags fit, use a concise temporary tag for that chat and flag it in one line - never edit this file to add a new tag without explicit user approval.
- Never put client, company or private project names in titles.
- When I say "retitle", name this conversation again based on where it is now, in the same format.
