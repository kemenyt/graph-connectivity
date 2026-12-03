{
  description = "Vertex and edge connectivity of undirected graphs by maximum flow";

  # flake.lock pins the revision; `nix flake update` moves it along the branch.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;

      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      # What cabal builds from, and nothing else: editing the README's prose or the
      # flake does not rebuild the package.
      src = lib.fileset.toSource {
        root = ./.;
        fileset = lib.fileset.unions [
          ./graph-connectivity.cabal
          ./LICENSE
          ./README.md
          ./app
          ./examples
          ./src
          ./test
        ];
      };

      # The package in nixpkgs' default Haskell set (GHC 9.10 on nixos-26.05); the build
      # runs the test suite. This is what `cabal2nix .` writes, inlined rather than
      # generated at evaluation time (callCabal2nix), so that every system's outputs
      # evaluate on any machine (`nix flake check --all-systems`). The dependencies
      # must follow the cabal file's; a missing one fails the build.
      package =
        pkgs:
        pkgs.haskellPackages.callPackage (
          {
            mkDerivation,
            base,
            containers,
            hspec,
            QuickCheck,
          }:
          mkDerivation {
            pname = "graph-connectivity";
            version = "0.1.0.0";
            inherit src;
            isLibrary = true;
            isExecutable = true;
            libraryHaskellDepends = [
              base
              containers
            ];
            executableHaskellDepends = [ base ];
            testHaskellDepends = [
              base
              containers
              hspec
              QuickCheck
            ];
            homepage = "https://github.com/kemenyt/graph-connectivity";
            description = "Vertex and edge connectivity of undirected graphs by maximum flow";
            license = lib.licenses.mit;
            mainProgram = "graph-connectivity";
          }
        ) { };
    in
    {
      packages = forAllSystems (pkgs: {
        default = package pkgs;
      });

      apps = forAllSystems (pkgs: {
        default = {
          type = "app";
          program = lib.getExe (package pkgs);
          meta.description = "Print the vertex and edge connectivity of an edge list";
        };
      });

      devShells = forAllSystems (pkgs: {
        # GHC with the library's and the tests' dependencies, and cabal-install.
        default = pkgs.haskellPackages.shellFor {
          packages = _: [ (package pkgs) ];
          nativeBuildInputs = [ pkgs.cabal-install ];
        };
      });

      checks = forAllSystems (pkgs: {
        default = package pkgs;
      });
    };
}
