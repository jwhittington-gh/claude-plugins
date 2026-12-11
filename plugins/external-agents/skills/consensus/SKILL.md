---
name: consensus
description: Two-model consensus. Claude (subagent) and Gemini (via the agy CLI) investigate the same plan, research question, or PR/code change independently, cross-examine each other for 1–2 rounds, then you report what they agree on, where they differ, and your verdict on each difference. Use when asked for "consensus", "a second opinion from Gemini", "have Claude and Gemini both look at", or to cross-check a plan, research answer, or review.
argument-hint: "[plan|research|review] <target> [--tier light|standard|deep] [--claude-model M] [--claude-effort E] [--gemini-model M]"
---

# Consensus

You are the **judge**, not a participant. Two independent agents do the investigation; you build the brief, relay between them, verify disputes yourself, and write the report. **Report only. Never edit code.**

Skill dir: `${CLAUDE_PLUGIN_ROOT}/skills/consensus` (if unset, the directory containing this file). Below, `$SKILL` means that path.

## 1. Scope

- **Mode**: first arg if it's `plan`, `research`, or `review`. Otherwise infer: PR number/URL, branch name, "diff", "changes" → `review`; a plan file path or "plan" → `plan`; anything else → `research`. State the mode you picked in one line.
- Read `$SKILL/references/<mode>.md`. It has the lens (what to look for) and report sections.
- **Gather the target**:
  - `review`: resolve the default branch (`git symbolic-ref --short refs/remotes/origin/HEAD`, never assume). Diff `origin/<default>...HEAD` plus uncommitted (`git diff HEAD`), or `gh pr diff <n>` / `gh pr view <n>` for a PR. **Write the diff to `$WD/diff.patch`** (Gemini has no shell and can't run git). List changed files and count changed lines.
  - `plan`: the plan file path (or the plan text from the conversation, written to the work dir).
  - `research`: the question, plus any paths, repos, or docs it concerns.
- Note repo rules the agents must honor: `CLAUDE.md`, `AGENTS.md`, `REVIEW.md` in the repo.
- Work dir: `WD=$(mktemp -d "${TMPDIR:-/tmp}/consensus-XXXX")`. Save everything there.

## 1b. Models

Defaults per mode live in `$SKILL/config/models.json`: three tiers (`light`, `standard`, `deep`), each with a Claude model + effort and a Gemini model, plus a default tier per mode. All modes default to `standard` (Claude `opus`, Gemini `gemini-4-hydrogen-high`). Never default to a model above opus (e.g. fable) unless the user names it. The user can override in `~/.claude/consensus-models.json` (deep-merged over the plugin config, so it survives plugin updates).

1. **Recommend a tier.** Check the target against `recommend.deep` / `recommend.light` in the config. A match picks that tier, otherwise use the mode's default.
2. **Apply.** User flags win over everything (`--tier`, `--claude-model`, `--claude-effort`, `--gemini-model`, or plain words like "use xhigh gemini" / "use sonnet"). Otherwise, if `auto_apply_recommendation` is true, use the recommended tier; if false, use the mode default and only mention the recommendation.
3. **Resolve**: `$SKILL/scripts/resolve-models.sh <mode> [--tier T] [--claude-model M] [--claude-effort E] [--gemini-model M]` prints `{tier, claude:{model,effort}, gemini:{model}}`. Valid Gemini models: `agy models`.
4. Print one line before starting: `Tier: deep (recommended: diff touches migrations) · Claude opus/xhigh · Gemini gemini-4-hydrogen-xhigh. Override with --tier/--claude-model/--gemini-model.`

## 2. Brief

Write `$WD/brief.md`, identical for both agents:
- Mode, goal, and the target (diff range / PR / plan path / question). For a review, give the diff command and changed-file list rather than pasting a huge diff; paste only if under ~400 lines.
- The lens from `references/<mode>.md`.
- Repo rules to honor (paths to CLAUDE.md etc.).
- Rules: read files in full where needed; every finding needs evidence (`file:line`, command output, or source URL); no speculation without marking `confidence: low`; read-only, no edits.
- For a review, point to `$WD/diff.patch` (absolute path) instead of a git command.
- Output: JSON matching `$SKILL/schemas/findings.json`. Claude ids `C1, C2…`; Gemini ids `G1, G2…`.

## 3. Round 1: independent, in parallel

Launch both in **one message**:

- **Claude**: `Agent` (subagent_type `general-purpose`, name it `consensus-claude`, `model` and `effort` from the resolved config), prompt = brief + "Return ONLY the findings JSON, ids C1…". Do not include your own opinion.
- **Gemini**: Bash with `run_in_background: true`:
  ```
  $SKILL/scripts/agy-run.sh --prompt-file $WD/brief-gemini.md --schema $SKILL/schemas/findings.json \
    --out $WD/gemini-r1.json --cwd <repo root> --model <resolved gemini model> [--timeout 15m]
  ```
  (`brief-gemini.md` = brief + "ids G1…".) The script makes agy read-only (deny rules for `write_file`, `command` and `mcp`; reads allowed) and writes `gemini-r1.json` plus `gemini-r1.json.conversation`. Gemini can't run shell commands, so anything it needs from git, gh or the CLI goes into `$WD` as a file and is named in the brief.

Save Claude's JSON to `$WD/claude-r1.json`. Wait for both.

**If Gemini fails** (non-zero exit, `agy` missing, auth: tell the user to run `! agy login`): don't fake consensus. Finish with Claude only, and put a **"Gemini unavailable: <reason>"** banner at the top of the report.

## 4. Round 2: cross-examination

Each agent gets the **other's** findings and responds per item: `agree` / `disagree` / `refine`, with evidence; may retract its own findings and add new ones. Output matches `$SKILL/schemas/crossexam.json`.

In one message:
- **Claude**: `SendMessage` to `consensus-claude` with Gemini's findings JSON + the instructions above.
- **Gemini**: write `$WD/r2-gemini.md` (Claude's findings + instructions), then `agy-run.sh --prompt-file $WD/r2-gemini.md --schema $SKILL/schemas/crossexam.json --out $WD/gemini-r2.json --conversation "$(cat $WD/gemini-r1.json.conversation)" --model <same model> --cwd <repo root>` in the background.

Tell both: agreeing only to be agreeable is useless. Disagree when the evidence says so.

## 5. Round 3 (only if needed)

Classify every finding:
- **Agreed**: the other agent said `agree`, or `refine` and the original author accepts it.
- **Disputed**: either side said `disagree`, or a `refine` changes severity or substance.
- **Single-source**: raised by one agent and never addressed (e.g. new in round 2).

If disputed items remain, send **only those** back to both agents once more (same channels; Gemini via `--conversation`), asking each for a final position and its best evidence. **Hard cap: one extra round.** Unresolved after that stays disputed.

## 6. Verify and judge

For every **disputed** and **single-source** item, check it yourself: open the cited `file:line`, run the read-only command, check the source. Rule on it: `Claude right`, `Gemini right`, `both partly`, or `unresolved` (say what would settle it). Don't rule without looking.

## 7. Report

Print in the terminal and save to `$WD/report.md`. Be brief: one line per item where possible, always with evidence.

```
## Consensus: <mode>: <target>
Tier: <tier> · Claude <model>/<effort> · Gemini <model> · rounds: <2|3>
<banner if Gemini unavailable>

### Agreed
- [severity] claim: evidence (C#/G#)

### Disputed
- claim
  - Claude: position + evidence
  - Gemini: position + evidence
  - Verdict: … because …

### Raised by one agent only
- [severity] claim (C#|G#): verified ✓ / not reproduced ✗ / unverified

### <mode-specific sections from references/<mode>.md>

### Bottom line
1–3 lines.
```

End with the path to `$WD` (complete absolute path) so the user can read the raw rounds.
