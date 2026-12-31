# Evaluates the module in a throwaway Home Manager configuration and checks
# the files and settings it produces. Run with `nix flake check`.
{
  pkgs,
  home-manager,
  self,
}:
let
  inherit (pkgs) lib;

  # Stand-in for the delta-nix package, which only exists on Linux.
  fakeDelta = pkgs.runCommand "delta-0.0.0" { version = "0.0.0"; } ''
    mkdir -p $out/bin $out/share/applications
    printf '#!/bin/sh\necho delta\n' > $out/bin/delta
    chmod +x $out/bin/delta
    touch $out/share/applications/delta.desktop
  '';

  mkHome =
    aiConfig:
    home-manager.lib.homeManagerConfiguration {
      pkgs = import pkgs.path {
        inherit (pkgs.stdenv.hostPlatform) system;
        config.allowUnfree = true;
      };
      modules = [
        self.homeManagerModules.default
        # Imported twice on purpose: a consumer may import it from several
        # aspects, which must not cause duplicate option declarations.
        self.homeManagerModules.default
        {
          home = {
            username = "test";
            homeDirectory = if pkgs.stdenv.hostPlatform.isDarwin then "/Users/test" else "/home/test";
            stateVersion = "26.11";
          };
          ai = aiConfig;
        }
      ];
    };

  enabled = mkHome {
    claude = {
      enable = true;
      settings.model = "opus";
    };
    delta = {
      enable = true;
      package = fakeDelta;
    };
  };

  disabled = mkHome { };

  cfg = enabled.config;
  claude = cfg.programs.claude-code;
  pkgNames = map lib.getName cfg.home.packages;

  assertions = [
    {
      ok = claude.enable && claude.mutableSettings;
      msg = "claude-code enabled with mutable settings";
    }
    {
      ok = claude.configDir == "${cfg.home.homeDirectory}/.claude";
      msg = "configDir is ~/.claude";
    }
    {
      ok =
        claude.settings.attribution == {
          commit = "";
          pr = "";
        };
      msg = "attribution defaults are set";
    }
    {
      ok = claude.settings.outputStyle == "Concise" && claude.settings.cleanupPeriodDays == 180;
      msg = "outputStyle and cleanupPeriodDays defaults are set";
    }
    {
      ok = claude.settings.modelSettings.claude-sonnet-5-5.effortLevel == "xhigh";
      msg = "Sonnet 5.5 runs at xhigh effort";
    }
    {
      ok =
        builtins.elem "Read(~/.ssh/id_*)" claude.settings.permissions.deny
        && builtins.elem "Bash(git commit --no-verify *)" claude.settings.permissions.deny
        && builtins.elem "Bash(git reset --hard)" claude.settings.permissions.ask
        && !(claude.settings.permissions ? allow);
      msg = "default deny and ask permissions are set, with no allow list";
    }
    {
      ok = lib.all (rules: builtins.head rules == "$defaults" && builtins.length rules > 1) (
        lib.attrValues claude.settings.autoMode
      );
      msg = "autoMode lists keep $defaults first and add rules";
    }
    {
      ok = lib.all (v: v == "off" || v == "name-only") (lib.attrValues claude.settings.skillOverrides);
      msg = "skillOverrides only use off or name-only";
    }
    {
      ok = claude.settings.model == "opus";
      msg = "ai.claude.settings is merged in";
    }
    {
      ok = cfg.home.activation ? claudeCodeSettings;
      msg = "settings.json merge runs on activation";
    }
    {
      ok = builtins.elem "zed-delta" pkgNames;
      msg = "zed-delta is installed when a package is given";
    }
    {
      ok = builtins.elem "claude-usage-tracker" pkgNames == pkgs.stdenv.hostPlatform.isDarwin;
      msg = "claude-usage-tracker only on macOS";
    }
    {
      ok = !disabled.config.programs.claude-code.enable;
      msg = "nothing is enabled by default";
    }
  ];

  failed = lib.filter (a: !a.ok) assertions;

  zedDelta = lib.findFirst (p: lib.getName p == "zed-delta") null cfg.home.packages;
in
{
  eval =
    if failed == [ ] then
      pkgs.runCommand "ai-config-eval" { } "touch $out"
    else
      throw "ai-config checks failed:\n${lib.concatMapStringsSep "\n" (a: "- ${a.msg}") failed}";

  # The files Home Manager links into ~/.claude must match content/ exactly.
  files = pkgs.runCommand "ai-config-files" { } ''
    set -eu
    home=${cfg.home-files}
    for dir in agents commands rules; do
      for f in ${self.lib.content}/$dir/*.md; do
        cmp "$f" "$home/.claude/$dir/$(basename "$f")"
      done
    done
    # The pinned ponytail plugin is linked as a personal plugin.
    test -e "$home/.claude/skills/ponytail/.claude-plugin/plugin.json"
    # settings.json is merged at activation, never linked.
    test ! -e "$home/.claude/settings.json"
    touch $out
  '';

  # Rules load into every session, so keep them small. Bytes stand in for
  # tokens (about 4 bytes each): 8 KiB per rule is about 2,000 tokens, and
  # 16 KiB for the always-on rules (no `paths:` frontmatter) about 4,000.
  budget = pkgs.runCommand "ai-config-budget" { } ''
    set -eu
    perRule=8192
    alwaysOnTotal=16384
    total=0
    for f in ${self.lib.content}/rules/*.md; do
      size=$(wc -c < "$f")
      if [ "$size" -gt "$perRule" ]; then
        echo "$(basename "$f") is $size bytes; the limit is $perRule" >&2
        exit 1
      fi
      # Path-scoped when the leading frontmatter block has a `paths:` key.
      if ! awk 'NR == 1 && $0 != "---" { exit 1 } NR > 1 && $0 == "---" { exit 1 } /^paths:/ { found = 1; exit } END { exit !found }' "$f"; then
        total=$((total + size))
      fi
    done
    if [ "$total" -gt "$alwaysOnTotal" ]; then
      echo "always-on rules total $total bytes; the limit is $alwaysOnTotal" >&2
      exit 1
    fi
    echo "always-on rules: $total bytes"
    touch $out
  '';

  # The settings this module generates, checked against SchemaStore's schema
  # pinned to a commit. The schema allows unknown top-level keys, so a new
  # Claude Code setting won't fail here, but a misspelled one won't either.
  # To update: take the latest commit touching the file and refresh the hash.
  settingsSchema =
    let
      schema = pkgs.fetchurl {
        url = "https://raw.githubusercontent.com/SchemaStore/schemastore/5e3e9063eb6dc7aec2bbe2cbbf851533610af7b7/src/schemas/json/claude-code-settings.json";
        hash = "sha256-H7fVciYosxxgjKXC+GpD/7CSz+4yqbhzv6eAxuC4aT0=";
      };
      settings = (pkgs.formats.json { }).generate "settings.json" claude.settings;
    in
    pkgs.runCommand "ai-config-settings-schema"
      {
        nativeBuildInputs = [ pkgs.check-jsonschema ];
      }
      ''
        check-jsonschema --schemafile ${schema} ${settings}
        touch $out
      '';

  markdownlint =
    pkgs.runCommand "ai-config-markdownlint"
      {
        nativeBuildInputs = [ pkgs.markdownlint-cli2 ];
      }
      ''
        set -eu
        cd ${self}
        markdownlint-cli2 '**/*.md'
        touch $out
      '';

  delta = pkgs.runCommand "ai-config-delta" { } ''
    set -eu
    test "$(${zedDelta}/bin/zed-delta)" = delta
    test ! -e ${zedDelta}/bin/delta
    test -e ${zedDelta}/share/applications/delta.desktop
    touch $out
  '';
}
