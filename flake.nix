{
  description = "Hushio music player - unofficial Nix flake";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in {
      packages = forAllSystems (system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true; # license badalne par hata sakte ho
          };
        in rec {
          hushio = pkgs.callPackage ./package.nix { };
          default = hushio;
        });

      apps = forAllSystems (system: {
        default = {
          type = "app";
          program = nixpkgs.lib.getExe self.packages.${system}.hushio;
        };
      });

      overlays.default = final: prev: {
        hushio = final.callPackage ./package.nix { };
      };
    };
}
