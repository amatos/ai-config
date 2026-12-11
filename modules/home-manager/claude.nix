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

      mutableSettings = true;
      settings = lib.recursiveUpdate {
        # Empty strings drop the Co-Authored-By commit trailer and the
        # "Generated with Claude Code" PR footer.
        attribution = {
          commit = "";
          pr = "";
        };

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
      } cfg.settings;
    };
  };
}
