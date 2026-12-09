{
  description = "Local environment to build the public Certora Prover and run it on Soroban contracts";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    # The nixpkgs version that gives z3 4.12.5 on Linux.
    nixpkgs-solvers.url = "github:nixos/nixpkgs/ae06b9c2d83cb5c8b12d7d0e32692e93d1379713";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flake-utils.url = "github:numtide/flake-utils";
    # cvlr-soroban, the library for the rules. The flake applies
    # patches/cvlr-soroban-sdk-28.patch to it.
    cvlr-soroban = {
      url = "github:Certora/cvlr-soroban/f0d411853f71d7049d8a758a97f5872572db17f4";
      flake = false;
    };
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-solvers,
      rust-overlay,
      flake-utils,
      cvlr-soroban,
      ...
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = import nixpkgs {
          inherit system;
          overlays = [ rust-overlay.overlays.default ];
        };

        # The JDK that builds and runs the prover.
        jdk = pkgs.jdk21;

        # Rust for the prover build and for the contracts. The contracts build
        # for wasm32-unknown-unknown or wasm32v1-none. A rust-toolchain.toml
        # file in a contract has no effect.
        rust = pkgs.rust-bin.stable.latest.default.override {
          extensions = [ "rust-src" ];
          targets = [
            "wasm32-unknown-unknown"
            "wasm32v1-none"
          ];
        };

        # The Python packages that the prover CLI needs.
        python = pkgs.python3.withPackages (
          p: with p; [
            click
            json5
            pycryptodome
            requests
            rich
            sly
            tabulate
            tqdm
            strenum
            jinja2
            wcmatch
            typing-extensions
          ]
        );

        # rustfilt is not in nixpkgs. The prover uses it for the call traces in
        # the reports.
        rustfilt = pkgs.rustPlatform.buildRustPackage rec {
          pname = "rustfilt";
          version = "0.2.2";
          src = pkgs.fetchCrate {
            inherit pname version;
            hash = "sha256-bQWLygOq9sTUUZECYgjWMXmObP/EnPYn3O9noKQRNeQ=";
          };
          cargoHash = "sha256-Eo4ICkuWtr2GpjX85ZvBzQA+Qgq0ioIID8+pfyV/vSM=";
          meta.mainProgram = "rustfilt";
        };

        # z3 4.12.5. On Linux, it comes from nixpkgs-solvers. On macOS, it is
        # the release binary of the z3 project, because the nixpkgs-solvers
        # build does not compile on macOS.
        z3Releases = {
          aarch64-darwin = {
            name = "z3-4.12.5-arm64-osx-11.0";
            hash = "sha256-Dkrqjn56UIZcNYKDFZkn2QVLWou4Vf0NjKIITSsweeU=";
          };
          x86_64-darwin = {
            name = "z3-4.12.5-x64-osx-11.7.10";
            hash = "sha256-SfDKEz5p75HGM4lkyQUNPBnQZKtU9cTch6KkTeN94+E=";
          };
        };
        z3 =
          if pkgs.stdenv.hostPlatform.isDarwin then
            let
              release = z3Releases.${system};
              src = pkgs.fetchzip {
                url = "https://github.com/Z3Prover/z3/releases/download/z3-4.12.5/${release.name}.zip";
                inherit (release) hash;
              };
            in
            pkgs.runCommand "z3-4.12.5" { } ''
              mkdir -p $out/bin
              cp ${src}/bin/z3 $out/bin/
            ''
          else
            nixpkgs-solvers.legacyPackages.${system}.z3_4_12;

        # The script that clones and builds the prover into $CERTORA.
        certoraSetup = pkgs.writeShellApplication {
          name = "certora-setup";
          # The prover build (gradlew) needs sed, xargs and coreutils.
          runtimeInputs = with pkgs; [
            git
            coreutils
            gnused
            findutils
          ];
          text = builtins.readFile ./scripts/certora-setup.sh;
        };

        # The script that runs three contracts and compares the results with
        # the expected results.
        certoraSmoke = pkgs.writeShellApplication {
          name = "certora-smoke";
          text = builtins.readFile ./scripts/certora-smoke.sh;
        };

        # cvlr-soroban with patches/cvlr-soroban-sdk-28.patch. The patch
        # changes the soroban-sdk version to 28.0.0.
        cvlrSoroban = pkgs.applyPatches {
          name = "cvlr-soroban";
          src = cvlr-soroban;
          patches = [ ./patches/cvlr-soroban-sdk-28.patch ];
        };

        # Every tool of the environment.
        tools =
          with pkgs;
          [
            jdk
            python
            rust
            rustfilt
            certoraSetup
            certoraSmoke
            # The SMT solvers that the prover uses.
            z3
            cvc5
            cvc4
            yices
            bitwuzla
            # llvm-symbolizer and llvm-dwarfdump.
            llvm
            # dot, to draw the graphs in the reports.
            graphviz
            git
            # The C compiler and linker. Cargo needs them for build scripts and
            # proc macros.
            stdenv.cc
          ]
          # killall, which the prover uses on Linux. macOS has killall.
          ++ lib.optional stdenv.hostPlatform.isLinux psmisc;
      in
      {
        # One folder with all the tools, for the Docker image.
        packages.default = pkgs.buildEnv {
          name = "certora-soroban-tools";
          paths = tools;
        };
        packages.cvlr-soroban = cvlrSoroban;

        devShells.default = pkgs.mkShell {
          name = "certora-soroban";
          packages = tools;

          shellHook = ''
            unset PYTHONPATH
            export JAVA_HOME=${jdk.home}
            # The root of this repo, also when the shell starts in a subfolder.
            root="$PWD"
            while [ "$root" != / ] && [ ! -f "$root/scripts/certora-setup.sh" ]; do
              root="$(dirname "$root")"
            done
            # The folder that certora-setup builds the prover into.
            export CERTORA="$root/.certora/installed"
            export PATH="$CERTORA:$PATH"
            # The prover source that certora-setup clones.
            export CERTORA_PROVER_SRC="$root/CertoraProver"
            # A link to the patched cvlr-soroban. The contracts use it as a path
            # dependency.
            mkdir -p "$root/vendor"
            ln -sfn ${cvlrSoroban} "$root/vendor/cvlr-soroban"
            unset root
            # Not a Certora key. The prover cannot send a job to the Certora cloud.
            export CERTORAKEY=local-only-not-a-certora-key
            # Without this variable, soroban-sdk 28 stops the build, because it
            # expects stellar-cli to run the build.
            export SOROBAN_SDK_BUILD_SYSTEM_SUPPORTS_SPEC_SHAKING_V2=1
          '';
        };

        formatter = pkgs.nixfmt;
      }
    );
}
