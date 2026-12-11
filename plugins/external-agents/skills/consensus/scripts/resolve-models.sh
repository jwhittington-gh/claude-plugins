#!/usr/bin/env bash
# Resolve models for a consensus run. Prints JSON: {tier, claude:{model,effort}, gemini:{model}}.
# Usage: resolve-models.sh <mode> [--tier T] [--claude-model M] [--claude-effort E] [--gemini-model M]
# Precedence: flags > ~/.claude/consensus-models.json > plugin config/models.json.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
base="$here/config/models.json"
user="${CONSENSUS_MODELS:-$HOME/.claude/consensus-models.json}"
mode="${1:?mode required}"; shift
tier="" cm="" ce="" gm=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --tier) tier="$2"; shift 2 ;;
    --claude-model) cm="$2"; shift 2 ;;
    --claude-effort) ce="$2"; shift 2 ;;
    --gemini-model) gm="$2"; shift 2 ;;
    *) echo "resolve-models: unknown arg $1" >&2; exit 2 ;;
  esac
done
cfg=$(if [[ -f "$user" ]]; then jq -s '.[0] * .[1]' "$base" "$user"; else cat "$base"; fi)
jq -n --argjson c "$cfg" --arg mode "$mode" --arg tier "$tier" --arg cm "$cm" --arg ce "$ce" --arg gm "$gm" '
  ($c.modes[$mode] // error("unknown mode " + $mode)) as $m
  | (if $tier != "" then $tier else $m.tier end) as $t
  | ($c.tiers[$t] // error("unknown tier " + $t)) as $tc
  | ($tc * ($m | del(.tier))) as $r
  | {tier: $t,
     claude: {model: (if $cm != "" then $cm else $r.claude.model end),
              effort: (if $ce != "" then $ce else $r.claude.effort end)},
     gemini: {model: (if $gm != "" then $gm else $r.gemini.model end)}}'
