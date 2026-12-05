{
  description = "sui";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    crane.url = "github:ipetkov/crane";
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      perSystem =
        {
          config,
          system,
          pkgs,
          lib,
          ...
        }:
        let
          rust = pkgs.rust-bin.fromRustupToolchainFile ./rust-toolchain.toml;
          rustDev = rust.override {
            extensions = [
              "rust-src"
              "rust-analyzer"
            ];
          };
          craneLib = (inputs.crane.mkLib pkgs).overrideToolchain rust;
          craneLibDev = (inputs.crane.mkLib pkgs).overrideToolchain rustDev;

          cargoToml = lib.importTOML ./Cargo.toml;

          commonArgs = {
            pname = "sui";
            inherit (cargoToml.package) version;
            src = lib.fileset.toSource {
              root = ./.;
              fileset = lib.fileset.unions [
                (craneLib.fileset.commonCargoSources ./.)
                ./tests/test.ico
              ];
            };
            strictDeps = true;
            cargoExtraArgs = "--locked --bin sui";
            doCheck = false;
          };
        in
        {
          _module.args.pkgs = import inputs.nixpkgs {
            inherit system;
            overlays = [ inputs.rust-overlay.overlays.default ];
          };

          packages = {
            sui = craneLib.buildPackage (
              commonArgs
              // {
                cargoArtifacts = craneLib.buildDepsOnly commonArgs;
                meta.mainProgram = "sui";
              }
            );

            default = config.packages.sui;
          };

          devShells.default = craneLibDev.devShell {
            packages = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.elfutils ];
          };
        };
    };
}
