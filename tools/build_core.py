"""Build Swarmbound's Rust backends and stage them in the Godot project."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
CRATE = ROOT / "rust"
OUT = ROOT / "godot/native"
TARGET = Path(os.environ.get("CARGO_TARGET_DIR", CRATE / "target")).resolve()
os.environ["CARGO_TARGET_DIR"] = str(TARGET)


def run(*args):
    subprocess.run(args, cwd=CRATE, check=True)


def build(triple, filename):
    args = ["cargo", "build", "--locked", "--release", "--lib", "--target", triple]
    if triple != "wasm32-unknown-unknown":
        args += ["--features", "extension"]
    run(*args)
    return TARGET / triple / "release" / filename


def android():
    ndk = Path(os.environ["ANDROID_NDK_HOME"])
    tools = next((ndk / "toolchains/llvm/prebuilt").iterdir()) / "bin"
    arm64, arm32 = "aarch64-linux-android", "armv7-linux-androideabi"
    for arch, tool in [(arm64, arm64), (arm32, "armv7a-linux-androideabi")]:
        key = "CARGO_TARGET_" + arch.replace("-", "_").upper()
        os.environ[key + "_LINKER"] = str(tools / (tool + "24-clang"))
        os.environ[key + "_RUSTFLAGS"] = "-C link-arg=-Wl,-z,max-page-size=16384"
    shutil.copy(build(arm64, "libswarmbound.so"), OUT / "libswarmbound.arm64.so")
    run("cargo", "fetch", "--locked")
    with tempfile.TemporaryDirectory() as stage:
        run("bash", ROOT / "tools/build-armv7.sh", CRATE, stage)
    shutil.copy(TARGET / arm32 / "release/libswarmbound.so", OUT / "libswarmbound.arm32.so")


def stage(platform):
    if platform == "web":
        shutil.copyfile(build("wasm32-unknown-unknown", "swarmbound.wasm"), OUT / "swarm.bin")
        return
    if platform == "android":
        android()
    elif platform == "macos":
        name = "libswarmbound.dylib"
        binaries = [build(cpu + "-apple-darwin", name) for cpu in ("x86_64", "aarch64")]
        run(os.environ.get("LIPO", "lipo"), "-create", *binaries, "-output", OUT / name)
    else:
        triple = os.environ.get("SWARM_WINDOWS_TARGET", "x86_64-pc-windows-msvc")
        if platform == "linux":
            triple = "x86_64-unknown-linux-gnu"
        name = "libswarmbound.so" if platform == "linux" else "swarmbound.dll"
        shutil.copy(build(triple, name), OUT / name)
    shutil.copyfile(CRATE / "swarm.gdextension", OUT / "swarm.gdextension")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("platforms", nargs="+", choices=["linux", "windows", "macos", "web", "android"])
    OUT.mkdir(exist_ok=True)
    for platform in parser.parse_args().platforms:
        stage(platform)
