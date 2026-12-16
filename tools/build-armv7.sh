#!/usr/bin/env bash
# Run after cargo fetch --locked with the NDK linker configured.
# Keep godot-ffi 0.5.6's original source and lockfile untouched.
set -euo pipefail
src=${1:?path to Swarmbound rust crate}
dst=${2:?empty staging directory}
: "${CARGO_TARGET_DIR:?set an absolute Cargo target directory}"
mkdir "$dst"
cp -R "$src"/{src,Cargo.toml,Cargo.lock} "$dst"
cd "$dst"
version=0.5.6
sha=84a796eeb5f0674e59eaf8803cd56dea152afd481d4571a6286a6e0bdb9dd223
grep -Fq "$sha" Cargo.lock
archives=("${CARGO_HOME:-$HOME/.cargo}"/registry/cache/index.crates.io-*/godot-ffi-"$version".crate)
archive=${archives[0]}
printf '%s  %s\n' "$sha" "$archive" | sha256sum -c -
tar -xzf "$archive"
cat >>Cargo.toml <<'END'

[patch.crates-io]
godot-ffi = { path = "godot-ffi-0.5.6" }
END
cat >>godot-ffi-0.5.6/src/lib.rs <<'END'

// ARM32 EABI: u64/f64 require 8-byte alignment, unlike pointers. Retain the
// generated storage size and all godot-core ABI checks. Only the Variant
// carrier needs extra alignment, so no other packed types change size.
#[cfg(all(target_arch = "arm", target_os = "android"))]
pub mod types {
    pub use crate::r#gen::central::types::*;
    #[repr(C, align(8))]
    #[derive(Clone, Copy)]
    pub struct OpaqueVariant(crate::r#gen::central::types::OpaqueVariant);
    const _: () = assert!(align_of::<OpaqueVariant>() == align_of::<u64>());
}
END
cargo build --lib --offline --target armv7-linux-androideabi --release --features extension
