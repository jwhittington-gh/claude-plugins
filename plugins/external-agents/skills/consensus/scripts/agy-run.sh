#!/usr/bin/env bash
# Run one read-only Gemini turn via agy and save structured output.
# Usage: agy-run.sh --prompt-file F --schema S --out O [--conversation ID] [--model M] [--timeout 15m] [--cwd DIR]
# Writes: O (structured JSON), O.raw.json (full agy response), O.conversation (id). Exit non-zero on any failure.
set -euo pipefail

model="gemini-4-hydrogen-high"
timeout="15m"
cwd="$PWD"
conversation=""
prompt_file="" schema="" out=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --prompt-file) prompt_file="$2"; shift 2 ;;
    --schema) schema="$2"; shift 2 ;;
    --out) out="$2"; shift 2 ;;
    --conversation) conversation="$2"; shift 2 ;;
    --model) model="$2"; shift 2 ;;
    --timeout) timeout="$2"; shift 2 ;;
    --cwd) cwd="$2"; shift 2 ;;
    *) echo "agy-run: unknown arg $1" >&2; exit 2 ;;
  esac
done

[[ -n "$prompt_file" && -n "$schema" && -n "$out" ]] || { echo "agy-run: --prompt-file, --schema, --out required" >&2; exit 2; }
abs() { (cd "$(dirname "$1")" && echo "$PWD/$(basename "$1")"); }
prompt_file=$(abs "$prompt_file"); schema=$(abs "$schema"); out=$(abs "$out")
command -v agy >/dev/null || { echo "agy-run: agy not on PATH" >&2; exit 3; }
command -v jq >/dev/null || { echo "agy-run: jq not on PATH" >&2; exit 3; }

# Read-only: deny wins over allow in agy. --mode plan is unusable headless (it drafts a plan and waits).
readonly_settings='{"permissions":{"allow":["read_file(*)"],"deny":["write_file(*)","command(*)","mcp(*)"]}}'
note=$'\n\n[Environment: shell commands, file writes and MCP are disabled. Use only your file-reading and search tools. Any diff you need is provided as a file path above.]'
args=(-p "$(cat "$prompt_file")$note" --sandbox --model "$model" --settings "$readonly_settings"
      --output-format json --json-schema "$schema" --print-timeout "$timeout")
[[ -n "$conversation" ]] && args+=(--conversation "$conversation")

cd "$cwd"
if ! agy "${args[@]}" >"$out.raw.json" 2>"$out.stderr"; then
  echo "agy-run: agy failed (see $out.stderr; run 'agy login' if auth)" >&2
  cat "$out.stderr" >&2
  exit 4
fi

status=$(jq -r '.status // empty' "$out.raw.json")
[[ "$status" == "SUCCESS" ]] || { echo "agy-run: status=$status" >&2; cat "$out.raw.json" >&2; exit 5; }

jq -r '.conversation_id' "$out.raw.json" >"$out.conversation"
if ! jq -e '.structured_output' "$out.raw.json" >"$out"; then
  echo "agy-run: no structured_output; raw response kept in $out.raw.json" >&2
  jq -r '.denied_actions // [] | map("denied: " + .action) | .[]' "$out.raw.json" >&2
  exit 6
fi
echo "agy-run: ok -> $out (conversation $(cat "$out.conversation"))"
