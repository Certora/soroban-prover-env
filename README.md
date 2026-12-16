# Certora Soroban Prover

This repo gives you the tools to build the open-source
[Certora Prover](https://github.com/Certora/CertoraProver) and run it on your
own machine on Soroban contracts. You can use a Nix shell or a Docker image.

The prover runs only on your machine. The environment sets `CERTORAKEY` to a
value that is not a Certora key, so the prover cannot send a job to the
Certora cloud.

## Use the Nix shell

You need [Nix](https://nixos.org/download/) with
[flakes](https://nixos.wiki/wiki/Flakes) enabled. To enable flakes, run:

```sh
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
```

We recommend [direnv](https://direnv.net/), which starts the shell when you go
into the repo folder.

1. Clone this repo and go into it.
2. Start the shell. With direnv, run `direnv allow` one time. Without direnv, run `nix develop`.
3. Build the prover: `certora-setup`. The first build takes about 5 minutes.
4. Make sure that the prover works: `certora-smoke`. The command runs three contracts and prints `OK` for each expected result.

## Use the Docker image

You need [Docker](https://docs.docker.com/get-docker/).

1. Build the image in this repo: `docker build -t soroban-prover .`
2. Make sure that the image works: `docker run --rm soroban-prover certora-smoke`

## Run the prover

Go to the folder of your contract and run the prover with your `.conf` file.

In the Nix shell:

```sh
certoraSorobanProver.py <file>.conf
```

With Docker:

```sh
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/work" soroban-prover certoraSorobanProver.py <file>.conf
```

`--user` runs the container as your user, so you own the files that the prover writes.

The prover writes the results to `emv-*/Reports/Results.txt`.

## Contracts with soroban-sdk 30

The example in `examples/stellar-token` is a small token with soroban-sdk
30.0.0 and three rules. Use it as a template for your contracts.

A contract with soroban-sdk 30 needs these settings:

1. In `Cargo.toml`, set the build target. With the Rust version of this
   environment, no soroban-sdk builds for the default target, so every
   contract needs this, whatever its soroban-sdk.

   ```toml
   [package.metadata.certora]
   target = "wasm32v1-none"
   ```

2. Use the `cvlr-soroban` in `vendor/cvlr-soroban`, as the example does. The
   Nix shell makes this link. It points to
   [cvlr-soroban](https://github.com/Certora/cvlr-soroban) 0.5.0, which is on
   soroban-sdk 30. In the Docker image, it is in
   `/opt/certora/vendor/cvlr-soroban`. You can also take it from GitHub:

   ```toml
   cvlr-soroban = { git = "https://github.com/Certora/cvlr-soroban", rev = "e9b0abca04b56515ac84b18bddf963d96d5e338b" }
   cvlr-soroban-derive = { git = "https://github.com/Certora/cvlr-soroban", rev = "e9b0abca04b56515ac84b18bddf963d96d5e338b" }
   ```

3. In the `.conf` file, set `"optimistic_loop": true` and `"loop_iter": "9"`
   or more. Soroban makes a name such as a storage key with a loop of up to 9
   steps. With a lower value, the prover removes all paths through storage, and
   every assert passes without a check.

Add a rule that ends with `cvlr_satisfy!(true)`, as `transfer_can_finish` in
the example does. If that rule fails, no path reaches the end of the contract
function, and the results of the other rules are not correct.

soroban-sdk expects `stellar contract build` to run the build and stops a plain
cargo build otherwise. The environment sets `STELLAR_CLI_VERSION=30.0.0` so
that the build goes through. For a contract with soroban-sdk 31 or later, set
`STELLAR_CLI_VERSION` to that major version, and use a `cvlr-soroban` on that
soroban-sdk.

## Contracts with soroban-sdk 22 or 25

A contract with soroban-sdk 22 or 25 needs the same settings, with the
`cvlr-soroban` of the branch for its soroban-sdk instead of the one in
`vendor`. Cargo fetches it from GitHub.

```toml
[dependencies]
soroban-sdk = "=22.0.8"   # or "=25.3.2"
cvlr = { version = "0.6.6", default-features = false }
cvlr-soroban = { git = "https://github.com/Certora/cvlr-soroban", rev = "f8ffb5c" }
cvlr-soroban-derive = { git = "https://github.com/Certora/cvlr-soroban", rev = "f8ffb5c" }

[package.metadata.certora]
target = "wasm32v1-none"
```

The branches and their current commits:

| soroban-sdk | branch           | commit    |
|-------------|------------------|-----------|
| 22          | `soroban-22.0.8` | `f8ffb5c` |
| 25          | `soroban-25.1.1` | `e69d7ac` |

Give the commit with `rev`, not the branch with `branch`, so that the build
gives the same result on every day.

For soroban-sdk 25, use `25.3.2`, not `25.1.1`. With `soroban-sdk = "=25.1.1"`,
cargo takes `soroban-sdk-macros` 25.3.1, and the build fails with
`cannot find IntoValForContractFn in soroban_sdk`.

## Known limits

The prover release in the image is from before some host functions of the
Soroban environment: the muxed address functions
(`get_address_from_muxed_address`, `get_id_from_muxed_address` and others),
the checked u256 and i256 arithmetic, the BLS12-381, BN254, Poseidon and
ML-DSA crypto, the TTL v2 extensions and the sparse map functions. A contract
that calls one of them gets a failed rule with the message
`Wasm function not exported: <module>/<function>`, and not a wrong result.
`MuxedAddress::address()` and `MuxedAddress::id()` call two of them, but only
on a muxed address that came in as a muxed address; a `MuxedAddress` made from
an `Address` does not.

The prover has the fix in review, and it comes with the next prover release.
Then build the image with that release, see the next section.

## Build a different prover version

Give a branch, tag or commit:

- Nix shell: `certora-setup <git-ref>`
- Docker: `docker build --build-arg PROVER_REF=<git-ref> -t soroban-prover .`

The Docker image builds the prover release `8.22.0` by default.

## Limits

The contracts build with the Rust version in `flake.lock`. A
`rust-toolchain.toml` file in a contract has no effect.

## License

This repo is confidential. You must not publish it or share it. See
[LICENSE](LICENSE).
