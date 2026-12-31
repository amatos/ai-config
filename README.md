# ai-config

Shared configuration for AI coding tools, as a Home Manager module. Used by
[magnanix](https://github.com/amatos/magnanix).

## Layout

| Path                    | What                                                                                        |
| ----------------------- | ------------------------------------------------------------------------------------------- |
| `content/rules/`        | Global rules (`~/.claude/rules/`)                                                           |
| `content/agents/`       | Subagents (`~/.claude/agents/`)                                                             |
| `content/commands/`     | Slash commands (`~/.claude/commands/`)                                                      |
| `modules/home-manager/` | The module: `ai.claude.*`, `ai.delta.*`                                                     |
| `tests/`                | `nix flake check`: evaluates the module, checks its files, settings schema and rule budgets |

The content is plain Markdown so other tools can reuse it; it's also exported
as `lib.content`.

## Use

```nix
# flake inputs
ai-config = {
  url = "github:amatos/ai-config";
  inputs.nixpkgs.follows = "nixpkgs";
  inputs.home-manager.follows = "home-manager";
};

# Home Manager
{
  imports = [ inputs.ai-config.homeManagerModules.default ];

  ai.claude.enable = true;
  ai.claude.settings = { };            # extra settings.json keys

  ai.delta.enable = true;
  ai.delta.package = null;             # Linux: delta-nix's package; macOS: use the cask
}
```

`claude-code` and `claude-usage-tracker` are unfree; the consumer has to allow
them.

### `ai.claude`

- Installs Claude Code through Home Manager's `programs.claude-code`, with
  `configDir = ~/.claude`.
- Agents, commands and rules are read-only store symlinks: edit them here.
- `~/.claude/settings.json` stays writable (Claude Code writes to it). On every
  switch Home Manager deep-merges the Nix settings into it (`mutableSettings`):
  Nix wins on the keys it sets, other keys are kept, and invalid JSON fails the
  switch. The defaults set `attribution` to empty strings, which stops Claude
  Code adding `Co-Authored-By` trailers and "Generated with Claude Code" lines.
- Defaults `model = "sonnet"` (use `/model opus` per session) and
  `outputStyle = "Concise"`; a `/config` change to either reverts on switch.
  Sonnet 5.5 runs at `xhigh` effort (`modelSettings`).
  `cleanupPeriodDays = 180` keeps transcripts for usage analysis.
- Default `permissions`: deny reading secrets (`.env`, SSH keys, AWS
  credentials, GnuPG), bypassing git hooks and a few catastrophic commands;
  ask before `git reset --hard`, force-push, `git clean -f` and `git rebase`.
  There is no allow list: the merge replaces lists, so one set here would wipe
  entries added through `/permissions` on every switch. Setting
  `permissions.deny` or `permissions.ask` in `ai.claude.settings` replaces that
  whole list.
- Default `autoMode` classifier rules: trust the `amatos` GitHub org; allow
  `rm` inside the repo, read-only interpreter one-liners and read-only shell
  chains; ask before a catastrophic `rm`. Each list starts with `$defaults`.
- Default `skillOverrides` for skills synced from the claude.ai account: Cowork
  and Google skills off, unused document and research skills name-only.
- Installs the [ponytail](https://github.com/DietrichGebert/ponytail) plugin,
  pinned to a release through `programs.claude-code.plugins`. To update it,
  change the tag and hash in `claude.nix`. The module also turns off the
  marketplace copy that an earlier version enabled.
- `usageTracker.enable` (default: on macOS) installs `claude-usage-tracker`.

### `ai.delta`

Installs `package` with its CLI renamed to `zed-delta`, since Delta's
`bin/delta` clashes with the `delta` git pager. Delta's agents run Claude Code,
so they use the `ai.claude` rules; Delta has no user config file of its own.

## Workflow

Nothing here runs on its own: a change reaches the machine only when the
consumer (magnanix) is rebuilt.

1. Edit here: rules, agents and commands in `content/`, settings and defaults
   in `modules/home-manager/`. Never edit the copies in `~/.claude/`; they are
   read-only store symlinks.
2. Run `nix flake check` and `nix fmt`.
3. Try it before pushing, from the consumer's checkout:

   ```sh
   darwin-rebuild switch --flake . --override-input ai-config path:$HOME/Developer/ai-config
   ```

4. Open a PR here and merge it. Then, in the consumer:

   ```sh
   nix flake update ai-config
   darwin-rebuild switch --flake .
   ```
