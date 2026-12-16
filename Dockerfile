# An image with all the tools of the flake and a built Certora Prover.
#
# Build: docker build -t soroban-prover .
# Run:   docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/work" soroban-prover certoraSorobanProver.py <file>.conf

# Stage 1: build the tools with Nix, then build the prover with the tools.
FROM nixos/nix:2.35.6 AS builder

# Nix cannot use its build sandbox in a container.
RUN printf '%s\n' 'experimental-features = nix-command flakes' 'sandbox = false' 'filter-syscalls = false' >> /etc/nix/nix.conf

WORKDIR /src
COPY flake.nix flake.lock ./
COPY scripts ./scripts
RUN nix build --out-link /opt/nix .#default \
 && nix build --out-link /cvlr-soroban .#cvlr-soroban \
 && mkdir -p /opt/certora/vendor \
 && cp -rL /cvlr-soroban /opt/certora/vendor/cvlr-soroban

# Copy the tools and every store path that they need to /closure.
RUN mkdir -p /closure/nix/store /closure/opt \
 && cp -a $(nix-store -qR /opt/nix) /closure/nix/store/ \
 && cp -a /opt/nix /closure/opt/nix

ENV CERTORA=/opt/certora/installed \
    CERTORA_PROVER_SRC=/opt/certora/CertoraProver
# The branch, tag or commit of the prover. The default is a release tag, so
# that two builds of the image give the same prover.
ARG PROVER_REF=8.22.0
RUN PATH=/opt/nix/bin:$PATH certora-setup $PROVER_REF

# Stage 2: the tools, the built prover, the prover test contracts, the example
# and the patched cvlr-soroban. The image has no Nix and no prover source.
FROM debian:bookworm-slim

# Cargo downloads the crates of the contracts over HTTPS.
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates \
 && rm -rf /var/lib/apt/lists/*

COPY --from=builder /closure/ /
COPY --from=builder /opt/certora/installed /opt/certora/installed
COPY --from=builder /opt/certora/CertoraProver/Public/TestSoroban /opt/certora/CertoraProver/Public/TestSoroban
# The example contract for certora-smoke, and the cvlr-soroban copy it uses.
COPY examples /opt/certora/examples
COPY --from=builder /opt/certora/vendor /opt/certora/vendor

# HOME is /tmp, so that cargo and Java can write their caches also when the
# container runs with --user and that user has no home folder.
# CERTORAKEY is not a Certora key. The prover cannot send a job to the Certora
# cloud.
# soroban-sdk expects stellar-cli to run the build, and stops the build without
# these variables. soroban-sdk 30 checks STELLAR_CLI_VERSION against its own
# major version; soroban-sdk 28 and 29 check the other variable.
ENV CERTORAKEY=local-only-not-a-certora-key \
    STELLAR_CLI_VERSION=30.0.0 \
    SOROBAN_SDK_BUILD_SYSTEM_SUPPORTS_SPEC_SHAKING_V2=1 \
    CERTORA=/opt/certora/installed \
    CERTORA_PROVER_SRC=/opt/certora/CertoraProver \
    PATH=/opt/certora/installed:/opt/nix/bin:$PATH \
    HOME=/tmp

WORKDIR /work
