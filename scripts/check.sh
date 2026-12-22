#!/bin/sh
# Runs the checks ci.yml runs, plus mutation testing, and prints one line for each.
# Usage: scripts/check.sh          format, lints, tests, coverage, dependencies, model check
#        scripts/check.sh --all    also mutation testing and the Kani proofs (about 10 minutes)
# Install the tools once with scripts/setup-tools.sh. Logs: target/check/<name>.log
set -u
cd "$(dirname "$0")/.."
export PATH="$HOME/.cargo/bin:$PATH"
logs="$PWD/target/check"
mkdir -p "$logs"
rm -f "$logs"/*.failed

run() { # name, command...
  name=$1; shift
  if "$@" > "$logs/$name.log" 2>&1; then echo "ok    $name"
  else echo "FAIL  $name (see target/check/$name.log)"; touch "$logs/$name.failed"; fi
}

# These share cargo's build folder, so they run one after another; the rest runs beside them.
{ run format cargo fmt --all --check
  run lints cargo clippy --locked --all-targets -- -D warnings
  run tests cargo test --locked --workspace; } &
run coverage cargo llvm-cov --locked -p acctswap-core \
  --fail-under-lines 100 --fail-under-functions 100 --fail-under-regions 100 &
run dependencies cargo deny check &
run model spec/check.sh &
wait
if [ "${1:-}" = "--all" ]; then
  # Mutants in a loop time out: cargo-mutants exits 3 for them, and they count as caught.
  run mutants sh -c 'cargo mutants -p acctswap-core -j2 -o target/check; s=$?; [ $s = 0 ] || [ $s = 3 ]' &
  run proofs cargo kani -p acctswap-core &
  wait
fi
if ls "$logs"/*.failed >/dev/null 2>&1; then exit 1; fi
