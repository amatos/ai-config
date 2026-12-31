# Claude Code: agents, slash commands and global rules from ../../content,
# plus settings.json defaults.
#
# Notes:
# - Agents, commands and rules in ~/.claude/ are read-only store symlinks: edit
#   them in content/, not in ~/.claude.
# - settings.json stays a regular, writable file, because Claude Code writes to
#   it at runtime (/config, "always allow" permissions, plugins). Home
#   Manager's `mutableSettings` deep-merges `ai.claude.settings` into it on
#   every switch: Nix wins on the keys it sets, other keys are left alone, and
#   a file that isn't valid JSON fails the switch instead of being overwritten.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.ai.claude;
  content = ../../content;
in
{
  options.ai.claude = {
    enable = lib.mkEnableOption "Claude Code with the shared agents, commands and rules";

    settings = lib.mkOption {
      type = (pkgs.formats.json { }).type;
      default = { };
      description = ''
        Extra keys merged into ~/.claude/settings.json on top of the defaults
        this module sets.
      '';
    };

    usageTracker.enable = lib.mkOption {
      type = lib.types.bool;
      default = pkgs.stdenv.hostPlatform.isDarwin;
      defaultText = lib.literalExpression "pkgs.stdenv.hostPlatform.isDarwin";
      description = "Whether to install claude-usage-tracker (macOS only, unfree).";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = lib.optionals cfg.usageTracker.enable [ pkgs.claude-usage-tracker ];

    programs.claude-code = {
      enable = true;

      # Set explicitly: since stateVersion 26.11 the default may move to
      # $XDG_CONFIG_HOME/claude, which would strand the existing ~/.claude.
      configDir = "${config.home.homeDirectory}/.claude";

      agentsDir = content + "/agents";
      commandsDir = content + "/commands";
      rulesDir = content + "/rules";

      # Third-party plugins, pinned to a release. To update, change the tag
      # and the hash in a PR, after reading what changed upstream.
      plugins.ponytail = pkgs.fetchFromGitHub {
        owner = "DietrichGebert";
        repo = "ponytail";
        tag = "v5.4.0";
        hash = "sha256-kNRJM+H0I8UQxFu32lFKUZIgwU7jwZzi5vlVH7XzuAg=";
      };

      mutableSettings = true;
      settings = lib.recursiveUpdate {
        # Empty strings drop the Co-Authored-By commit trailer and the
        # "Generated with Claude Code" PR footer.
        attribution = {
          commit = "";
          pr = "";
        };

        # Sonnet for day-to-day work; switch per session with `/model opus`.
        model = "sonnet";
        # Sonnet at xhigh effort: more thinking per turn, closer to Opus.
        # Other models keep their upstream default effort.
        modelSettings.claude-sonnet-5-5.effortLevel = "xhigh";
        # Pinned so every machine matches; a /config change reverts on switch.
        outputStyle = "Concise";
        # Keep transcripts for 180 days instead of 30, for usage analysis.
        cleanupPeriodDays = 180;

        # A small guardrail set, not a sandbox: Bash rules are prefix matches,
        # so a reordered command (`git push origin main --force`) gets past
        # them. No allow list on purpose. The settings merge replaces lists
        # rather than appending, so a Nix allow list would wipe entries added
        # at runtime through /permissions on every switch.
        permissions = {
          deny = [
            # Secrets
            "Read(**/.env)"
            "Read(**/.env.*)"
            "Read(~/.ssh/id_*)"
            "Read(~/.aws/credentials)"
            "Read(~/.gnupg/**)"
            # Bypassing git hooks
            "Bash(git commit --no-verify *)"
            "Bash(git commit -n *)"
            "Bash(git push --no-verify *)"
            "Bash(git config core.hooksPath *)"
            "Bash(pre-commit uninstall *)"
            # Catastrophic
            "Bash(rm -rf /)"
            "Bash(rm -rf ~)"
            "Bash(sudo rm *)"
            "Bash(sudo dd *)"
            "Bash(mkfs*)"
            "Bash(diskutil eraseDisk *)"
          ];
          ask = [
            "Bash(git reset --hard)"
            "Bash(git reset --hard *)"
            "Bash(git push --force*)"
            "Bash(git push -f *)"
            "Bash(git clean -f*)"
            "Bash(git rebase)"
            "Bash(git rebase *)"
          ];
        };

        # Skills synced from the claude.ai account that go unused here.
        # "off" hides a skill; "name-only" keeps it callable but drops its
        # description from every session's skill listing. Objects merge key by
        # key, so overrides set at runtime survive a switch. Skills that the
        # host tells the agent to load (browser, computer use, docs) are left
        # alone.
        skillOverrides = {
          # Cowork-only, or needs Google connectors that aren't authorized.
          "cowork-plugin-management:cowork-plugin-customizer" = "off";
          "cowork-plugin-management:create-cowork-plugin" = "off";
          "anthropic-skills:morning" = "off";
          "anthropic-skills:google-workspace" = "off";
          # Unused so far, but worth keeping callable.
          "anthropic-skills:deep-research" = "name-only";
          "anthropic-skills:docx" = "name-only";
          "anthropic-skills:import-memory" = "name-only";
          "anthropic-skills:pdf" = "name-only";
          "anthropic-skills:pptx" = "name-only";
          "anthropic-skills:skill-creator" = "name-only";
          "anthropic-skills:xlsx" = "name-only";
        };

        # Turns off the marketplace copy of ponytail that an earlier version
        # of this module enabled. The settings merge never removes a key, so
        # only `false` stops it loading twice beside the pinned plugin.
        enabledPlugins."ponytail@ponytail" = false;

        # Prose rules for the auto-mode classifier; "$defaults" keeps the
        # built-in rules at that position.
        # https://code.claude.com/docs/en/auto-mode-config
        autoMode = {
          environment = [
            "$defaults"
            "Source control: GitHub org github.com/amatos/*. Repos under it are trusted to clone, push, branch, and open or update pull requests against."
          ];
          allow = [
            "$defaults"
            "Running `rm` to delete files inside the current working repository is routine and safe: allow without confirmation, including recursive deletion of ordinary subdirectories such as build outputs, caches, vendored dependencies, test fixtures, and git worktrees."
            "Running inline interpreters for read-only inspection (`python -c`, `python3 -c`, `node -e`, `ruby -e`, `perl -e`) to parse JSON, read a config file, or compute and print a value is routine and safe: allow without confirmation. Require confirmation only when such a one-liner writes or deletes files, or sends data outside the working repository."
            "Read-only compound shell chains that combine already-safe inspection tools (cd, ls, cat, head, tail, wc, sort, uniq, grep, rg, jq, `sed -n`, `awk` print, `find` without -delete/-exec, and git status/log/diff/show) with `&&` or `|` are routine and safe: allow without confirmation."
          ];
          soft_deny = [
            "$defaults"
            "Require confirmation before a forced or recursive `rm` that could be catastrophic: deleting the entire working repository, removing any path outside the current repo, or wiping large or untracked directory trees. Deleting individual files or ordinary subdirectories inside the repo does not need confirmation."
          ];
        };
      } cfg.settings;
    };
  };
}
