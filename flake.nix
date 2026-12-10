{
  description = "Shared configuration for AI coding tools (Claude Code, Delta)";

  # Used only by `checks`; the Home Manager module itself takes pkgs from the
  # consumer. Consumers should make these follow their own inputs.
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
    }:
    let
      systems = [
        "aarch64-darwin"
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      homeManagerModules = {
        default = ./modules/home-manager;
        ai-config = self.homeManagerModules.default;
      };

      # Raw content, for tools or setups that don't use Home Manager.
      lib.content = ./content;

      checks = forAllSystems (
        system:
        import ./tests {
          pkgs = nixpkgs.legacyPackages.${system};
          inherit home-manager self;
        }
      );

      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);
    };
}
