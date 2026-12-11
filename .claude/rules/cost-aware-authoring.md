# Cost-aware Authoring

Adapted from ai-assistant-instructions' `cost-aware-authoring.md`. Read before adding or
editing a rule, agent, command, hook or setting in this repo.

## Levers, ranked by impact

1. **Cache hit rate.** A cache write costs about 1.25x; a cache read a fraction of that.
   Anything that forces a fresh write pays again for the rest of the session.
2. **Turn count.** Fewer round trips beat a shorter prompt. Batch related lookups.
3. **Model per task,** measured as cost per completed task, not per token. A cheap model that
   needs a retry can cost more than the expensive one.
4. **Output tokens.** A worker's one-line or schema'd result beats a prose report.

## Cache-breakers

Changing the model, effort level, connected MCP servers, or anything injected into the system
prompt (hook output, tool availability) mid-session invalidates the cached prefix. Defaults
set here should not make a session change them partway through.

## Startup context

- Every always-on rule, skill description and injected hook line is resent every turn of every
  session. Put situational guidance behind `paths:` frontmatter; `nix flake check` enforces
  the byte budgets in `tests/default.nix`.
- Prefer per-project or per-topic skills and plugins over global ones for anything most
  sessions don't need.
- Filter heavy tool output (API lists, logs) with `jq` before it reaches the model.

## This repo

- `content/rules/` ships to every machine: global and personal only. A concern of one project
  belongs in that project's `.claude/`, not here.
- `settings.json` is merged with jq `*`: objects merge key by key, lists are replaced. Never set
  a list that something else writes at runtime (`permissions.allow`, `hooks.*`).
- Hooks go in a plugin via `programs.claude-code.plugins`, never `settings.hooks`.
