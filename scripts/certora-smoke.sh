# shellcheck shell=bash
# Run three Soroban contracts with the prover and compare the results with the
# expected results.
#   hello_world     A prover test with a committed .wasm. The rule must be
#                   violated.
#   metadata_build  A prover test that cargo builds. The rule must be verified.
#   stellar-token   The example in examples/ with soroban-sdk 28 and
#                   stellar-tokens 0.8.0. Two rules must be verified and one
#                   rule must be violated.
# The CLI gives exit code 1 for a violated rule and for an error, so the check
# reads the result lines of the output.

: "${CERTORA_PROVER_SRC:?run this inside the dev shell (nix develop or direnv)}"
[ -f "$CERTORA/emv.jar" ] || { echo "No prover in $CERTORA. Run certora-setup first." >&2; exit 1; }

tests="$CERTORA_PROVER_SRC/Public/TestSoroban"
# The examples folder is next to the prover source, in the repo and in the
# image.
examples="$CERTORA_PROVER_SRC/../examples"
failed=0

# Usage: check <dir> <conf> <expected line>...
check() {
  local dir="$1" conf="$2" log want
  shift 2
  log="$(mktemp)"
  echo "== $dir/$conf"
  (cd "$dir" && certoraSorobanProver.py "$conf") 2>&1 | tee "$log" || true
  for want in "$@"; do
    if grep -q "^$want" "$log"; then
      echo "== OK: $want"
    else
      echo "== FAILED: $dir has no line that starts with \"$want\"" >&2
      failed=1
    fi
  done
  rm -f "$log"
}

check "$tests/hello_world" hello_world.conf "Violated: hello-Assertions"
check "$tests/metadata_build" Manifest.conf "Verified: answer_is_42-Assertions"
check "$examples/stellar-token" Token.conf \
  "Verified: transfer_can_finish" \
  "Verified: transfer_moves_amount-Assertions" \
  "Violated: transfer_keeps_balance-Assertions"
exit "$failed"
