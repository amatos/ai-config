# Home Manager module: shared configuration for AI coding tools.
#
# Everything is opt-in under `ai.*`. Packages that don't come from nixpkgs
# (Delta) are passed in by the consumer, so this flake has no runtime inputs.
#
# Exported as a path (not a function value), so importing it from several
# places in one configuration is deduplicated by the module system.
{
  imports = [
    ./claude.nix
    ./delta.nix
  ];
}
