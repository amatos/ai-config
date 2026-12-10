# Delta (Zed's AI coding app). Its agents run Claude Code, so they pick up the
# rules, agents and commands from ./claude.nix; Delta itself has no
# user-level config file to manage.
#
# Notes:
# - There's no default package: on Linux pass the one from
#   github:zed-industries/delta-nix (Linux-only); on macOS use the
#   `zed-delta` Homebrew cask and leave `package` unset.
# - The CLI is exposed as `zed-delta`, because Delta's `bin/delta` collides
#   with the `delta` git pager. Its desktop entries call the original store
#   path, so they keep working.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.ai.delta;

  renamed = pkgs.runCommand "zed-delta-${cfg.package.version or "unstable"}" { } ''
    mkdir -p $out/bin
    ln -s ${cfg.package}/bin/delta $out/bin/zed-delta
    if [ -e ${cfg.package}/bin/delta-app ]; then
      ln -s ${cfg.package}/bin/delta-app $out/bin/delta-app
    fi
    if [ -e ${cfg.package}/share ]; then
      ln -s ${cfg.package}/share $out/share
    fi
  '';
in
{
  options.ai.delta = {
    enable = lib.mkEnableOption "Delta";

    package = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      description = ''
        The Delta package to install, exposed as `zed-delta`. Null installs
        nothing (e.g. on macOS, where Delta comes from a Homebrew cask).
      '';
    };
  };

  config = lib.mkIf (cfg.enable && cfg.package != null) {
    home.packages = [ renamed ];
  };
}
