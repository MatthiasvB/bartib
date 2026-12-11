{
  description = "bartib - a simple timetracker for the command line";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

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

      cargoToml = lib.importTOML ./Cargo.toml;

      bartib =
        {
          lib,
          rustPlatform,
          installShellFiles,
          secondPrecision ? false,
        }:
        rustPlatform.buildRustPackage {
          pname = cargoToml.package.name;
          inherit (cargoToml.package) version;

          src = lib.fileset.toSource {
            root = ./.;
            fileset = lib.fileset.unions [
              ./Cargo.toml
              ./Cargo.lock
              ./src
              ./misc
            ];
          };

          cargoLock.lockFile = ./Cargo.lock;

          buildFeatures = lib.optional secondPrecision "second-precision";

          nativeBuildInputs = [ installShellFiles ];

          postInstall = ''
            installShellCompletion --cmd bartib \
              --bash misc/bartibCompletion.sh \
              --fish misc/bartib.fish \
              --zsh misc/_bartib
          '';

          meta = {
            inherit (cargoToml.package) description homepage;
            license = lib.licenses.gpl3Plus;
            mainProgram = "bartib";
          };
        };
    in
    {
      overlays.default = final: _prev: {
        bartib = final.callPackage bartib { };
      };

      packages = forAllSystems (pkgs: {
        default = self.packages.${pkgs.stdenv.hostPlatform.system}.bartib;
        bartib = pkgs.callPackage bartib { };
        bartib-second-precision = pkgs.callPackage bartib { secondPrecision = true; };
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          inputsFrom = [ self.packages.${pkgs.stdenv.hostPlatform.system}.bartib ];
          packages = with pkgs; [
            clippy
            rustfmt
            rust-analyzer
          ];
          RUST_SRC_PATH = pkgs.rustPlatform.rustLibSrc;
        };
      });

      checks = forAllSystems (pkgs: {
        inherit (self.packages.${pkgs.stdenv.hostPlatform.system}) bartib bartib-second-precision;
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
