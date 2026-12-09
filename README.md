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

## Contracts with soroban-sdk 28

The example in `examples/stellar-token` is a token from OpenZeppelin
`stellar-tokens` 0.8.0 with soroban-sdk 28.0.0, and three rules. Use it as a
template for your contracts.

A contract with soroban-sdk 28 needs these settings:

1. In `Cargo.toml`, set the build target. soroban-sdk 28 does not build for the
   default target.

   ```toml
   [package.metadata.certora]
   target = "wasm32v1-none"
   ```

2. Use the `cvlr-soroban` in `vendor/cvlr-soroban`, as the example does. The
   Nix shell makes this link. It points to `cvlr-soroban` with
   `patches/cvlr-soroban-sdk-28.patch`, which changes soroban-sdk to 28.0.0.
   In the Docker image, it is in `/opt/certora/vendor/cvlr-soroban`.
3. In the `.conf` file, set `"optimistic_loop": true` and `"loop_iter": "9"`
   or more. Soroban makes a name such as a storage key with a loop of up to 9
   steps. With a lower value, the prover removes all paths through storage, and
   every assert passes without a check.

Add a rule that ends with `cvlr_satisfy!(true)`, as `transfer_can_finish` in
the example does. If that rule fails, no path reaches the end of the contract
function, and the results of the other rules are not correct.

## Build a different prover version

Give a branch, tag or commit:

- Nix shell: `certora-setup <git-ref>`
- Docker: `docker build --build-arg PROVER_REF=<git-ref> -t soroban-prover .`

## Limits

The contracts build with the Rust version in `flake.lock`. A
`rust-toolchain.toml` file in a contract has no effect.

## License

This repo is confidential. You must not publish it or share it. See
[LICENSE](LICENSE).
