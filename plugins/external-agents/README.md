# external-agents

Run external agent CLIs alongside Claude.

## consensus

`/external-agents:consensus [plan|research|review] <target> [--tier light|standard|deep] [--claude-model M] [--gemini-model M]`

Claude (a subagent) and Gemini (via `agy`) investigate the same thing independently, cross-examine each other for 1–2 rounds, then the main session verifies the disputes and reports what's agreed, what's disputed (with a verdict) and what only one agent raised. It reports only and never edits.

Needs `agy` on PATH and signed in (`agy login`), plus `jq`. Gemini runs read-only: agy deny rules block writes, shell commands and MCP.

### Models

`skills/consensus/config/models.json` sets a default tier for each mode:

| Tier | Claude | Gemini |
|---|---|---|
| `light` | sonnet, medium effort | gemini-4-hydrogen-medium |
| `standard` (default) | opus, high effort | gemini-4-hydrogen-high |
| `deep` | opus, xhigh effort | gemini-4-hydrogen-xhigh |

The skill recommends a tier from the size and risk of the ask. To override per run, use the flags above. To override permanently, put a partial config in `~/.claude/consensus-models.json`, e.g. `{"modes":{"review":{"tier":"deep"}}}`.
