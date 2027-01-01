"""Build the local Godot extension before importing the project or exporting a game."""
import argparse
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
CRATE = ROOT / "native" / "foundations"
BIN = ROOT / "native" / "bin"
LIBRARIES = {"Windows": "pirate_foundations.dll", "Linux": "libpirate_foundations.so"}


def build_host(scratch):
    host = platform.system()
    if host not in LIBRARIES or platform.machine().lower() not in {"amd64", "x86_64"}:
        raise SystemExit("Native builds support x86-64 Windows and Linux.")
    subprocess.run(
        ["cargo", "build", "--release", "--locked", "--target-dir", str(scratch)],
        cwd=CRATE, check=True,
    )
    return scratch / "release" / LIBRARIES[host]


def build_linux(scratch):
    """Cross-build from Windows. Only the Rust crate and locked dependencies enter Docker."""
    vendor = scratch / "vendor"
    subprocess.run(["cargo", "vendor", "--locked", str(vendor)], cwd=CRATE, check=True)
    config = scratch / "vendor.toml"
    config.write_text(
        '[source.crates-io]\nreplace-with = "vendored"\n[source.vendored]\ndirectory = "/vendor"\n',
        encoding="ascii",
    )
    output = scratch / "linux"
    output.mkdir()
    subprocess.run([
        "docker", "run", "--rm", "--network", "none",
        "--mount", f"type=bind,source={CRATE},target=/crate,readonly",
        "--mount", f"type=bind,source={vendor},target=/vendor,readonly",
        "--mount", f"type=bind,source={config},target=/opt/cargo/vendor.toml,readonly",
        "--mount", f"type=bind,source={output},target=/out",
        "-w", "/crate", "rust:1.96-slim-bookworm", "sh", "-ec",
        "cargo --config /opt/cargo/vendor.toml build --release --locked --offline "
        "--target-dir /tmp/cargo -j 5 && cp /tmp/cargo/release/libpirate_foundations.so /out/",
    ], check=True)
    return output / LIBRARIES["Linux"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--with-linux", action="store_true", help="Also build Linux on Windows with Docker.")
    args = parser.parse_args()
    (ROOT / "build").mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=ROOT / "build", prefix="rust-") as temp:
        scratch = Path(temp)
        libraries = [build_host(scratch)]
        if args.with_linux and platform.system() == "Windows":
            libraries.append(build_linux(scratch))
        BIN.mkdir(parents=True, exist_ok=True)
        for library in libraries:
            shutil.copy2(library, BIN)
        shutil.copy2(CRATE / "foundation.gdextension", BIN)
