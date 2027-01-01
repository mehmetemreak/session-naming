#!/usr/bin/env sh
# One-shot PreInvocation hook for Google Antigravity (macOS / Linux).
# Requires jq.
# Note: see README.md for what has been tested.

set -eu

raw="$(cat || true)"
[ -z "$raw" ] && { printf '{}\n'; exit 0; }

if ! command -v jq >/dev/null 2>&1; then
  printf '{}\n'
  exit 0
fi

inv_num="$(printf '%s' "$raw" | jq -r '.invocationNum // empty' 2>/dev/null || true)"
if [ -n "$inv_num" ] && [ "$inv_num" != "0" ]; then
  printf '{}\n'
  exit 0
fi

artifact_dir="$(printf '%s' "$raw" | jq -r '.artifactDirectoryPath // empty' 2>/dev/null || true)"
conv_id="$(printf '%s' "$raw" | jq -r '.conversationId // empty' 2>/dev/null || true)"

if [ -z "$artifact_dir" ]; then
  printf '{}\n'
  exit 0
fi

state_dir="$artifact_dir/scratch"
state_file="$state_dir/.rename_hook_state.json"

if [ -f "$state_file" ]; then
  nudged="$(jq -r '.nudged // false' "$state_file" 2>/dev/null || printf 'false')"
  if [ "$nudged" = "true" ]; then
    printf '{}\n'
    exit 0
  fi
fi

mkdir -p "$state_dir" 2>/dev/null || true
jq -nc --arg id "$conv_id" '{conversationId: $id, nudged: true}' > "$state_file" 2>/dev/null || true

printf '{"injectSteps":[{"systemMessage":{"systemMessage":"Conversation naming rule: Rename this conversation now via ConversationService/UpdateConversation using the canonical `[Domain] Topic` rules in `~/.gemini/config/rules/session-naming.md` (single source of truth). Skip if it is already titled with a `[Domain] Topic` prefix."}}]}\n'
