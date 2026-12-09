# shellcheck shell=bash
# Clone the Certora Prover and build it into $CERTORA.
#
# Usage: certora-setup [git-ref]
#   git-ref  The branch, tag or commit to build. The default is the current
#            checkout, or the default branch for a new clone.

: "${CERTORA:?set CERTORA to the folder for the prover build}"
: "${CERTORA_PROVER_SRC:?set CERTORA_PROVER_SRC to the folder for the prover source}"

ref="${1:-}"

if [ ! -d "$CERTORA_PROVER_SRC/.git" ]; then
  git clone https://github.com/Certora/CertoraProver.git "$CERTORA_PROVER_SRC"
fi

cd "$CERTORA_PROVER_SRC" || exit 1
if [ -n "$ref" ]; then
  git fetch origin "$ref"
  git checkout --detach FETCH_HEAD
fi

mkdir -p "$CERTORA"
# The build uses Java 21. With Java 21, the Kotlin compiler gives warnings, so
# the build does not treat warnings as errors.
./gradlew copy-assets -Pjava.version=21 -Pkotlin.warningsAsErrors=false
[ -f "$CERTORA/emv.jar" ] || { echo "The build did not make $CERTORA/emv.jar." >&2; exit 1; }

echo "The prover is in $CERTORA (commit $(git rev-parse --short HEAD))."
