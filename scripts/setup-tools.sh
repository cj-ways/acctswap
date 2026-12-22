#!/bin/sh
# Installs what scripts/check.sh needs: cargo-llvm-cov, cargo-mutants, cargo-deny, Kani and the
# TLA+ jar. Skips what is there already. Needs Rust (rustup), curl and, for TLA+, Java 11+.
# Usage: scripts/setup-tools.sh
set -eu
export PATH="$HOME/.cargo/bin:$PATH"

rustup component add rustfmt clippy llvm-tools-preview

missing=
for tool in cargo-llvm-cov cargo-mutants cargo-deny; do
  command -v "$tool" >/dev/null || missing="$missing $tool"
done
# shellcheck disable=SC2086 # one word per tool
[ -z "$missing" ] || cargo install --locked $missing

# The version ci.yml uses.
kani=0.68.0
if ! cargo kani --version 2>/dev/null | grep -q "$kani"; then
  cargo install --locked --force kani-verifier --version "$kani"
  cargo kani setup
fi

# The path spec/check.sh looks in, and the checksum in spec/README.md.
jar="$HOME/.cache/tla/tla2tools-1.7.4.jar"
if [ ! -f "$jar" ]; then
  mkdir -p "$(dirname "$jar")"
  curl -sSfL -o "$jar.part" https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar
  sum=936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88
  got=$( (sha256sum "$jar.part" 2>/dev/null || shasum -a 256 "$jar.part") | cut -d' ' -f1)
  [ "$got" = "$sum" ] || { echo "wrong checksum for the TLA+ jar" >&2; rm -f "$jar.part"; exit 1; }
  mv "$jar.part" "$jar"
fi
echo "tools ready: run scripts/check.sh"
