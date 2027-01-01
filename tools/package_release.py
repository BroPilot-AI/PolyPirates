"""Create and verify the two PolyPirates release archives. Requires Python 3.9+."""
import argparse
import gzip
import hashlib
import json
import os
from pathlib import Path
import shutil
import tarfile
import tempfile
import zipfile

DOCUMENTS = ("LICENSE", "LICENSE.godot.txt", "README.md", "THIRD_PARTY_NOTICES.md")


def digest(stream):
    h = hashlib.sha256()
    for block in iter(lambda: stream.read(1024 * 1024), b""):
        h.update(block)
    return h.hexdigest()


def sha256(path):
    with path.open("rb") as stream:
        return digest(stream)


def package(project, builds, destination):
    """Use release exports with embedded packs. Never alter an input binary."""
    destination.mkdir(parents=True, exist_ok=True)
    results = {}
    for platform, binary, library, extension in (
        ("Windows", "PolyPirates.exe", "pirate_foundations.dll", ".zip"),
        ("Linux", "PolyPirates.x86_64", "libpirate_foundations.so", ".tar.gz"),
    ):
        files = [project / name for name in DOCUMENTS] + [builds / binary, builds / library]
        if not all(f.is_file() for f in files):
            raise FileNotFoundError(f"Missing release input for {platform}")
        if sha256(builds / library) != sha256(project / "native" / "bin" / library):
            raise ValueError(f"Export does not match the current native library for {platform}")
        with (builds / binary).open("rb") as fp:
            fp.seek(-4, os.SEEK_END)
            if fp.read(4) != b"GDPC":
                raise ValueError(f"An embedded Godot pack is required in {binary}")
        members = {"PolyPirates/" + f.name: f for f in files}
        expected = {name: sha256(f) for name, f in members.items()}
        archive = destination / ("PolyPirates-" + platform + extension)
        if archive.exists():
            raise FileExistsError(f"Choose a new output directory for {archive}")
        with tempfile.TemporaryDirectory(dir=destination) as temp:
            candidate = Path(temp) / archive.name
            actual = {}
            if platform == "Windows":
                with zipfile.ZipFile(candidate, "x", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
                    for name, f in members.items():
                        z.write(f, name)
                with zipfile.ZipFile(candidate) as z:
                    if z.namelist() != list(expected):
                        raise ValueError("Unexpected Windows archive members")
                    for name in expected:
                        with z.open(name) as fp:
                            actual[name] = digest(fp)
            else:
                with candidate.open("xb") as output:
                    with gzip.GzipFile(filename="", fileobj=output, mode="wb", compresslevel=9, mtime=0) as gz:
                        with tarfile.open(fileobj=gz, mode="w|", format=tarfile.USTAR_FORMAT) as tar:
                            for name, f in members.items():
                                item = tarfile.TarInfo(name)
                                item.size = f.stat().st_size
                                item.mode = 0o755 if f.name == binary else 0o644
                                with f.open("rb") as fp:
                                    tar.addfile(item, fp)
                with tarfile.open(candidate, "r:gz") as tar:
                    if tar.getnames() != list(expected):
                        raise ValueError("Unexpected Linux archive members")
                    for item in tar:
                        if not item.isfile() or (item.name.endswith(binary) and item.mode != 0o755):
                            raise ValueError(f"Invalid type or permissions for {item.name}")
                        with tar.extractfile(item) as fp:
                            actual[item.name] = digest(fp)
            if actual != expected:
                raise ValueError(f"Archive member checksum mismatch for {platform}")
            with candidate.open("rb") as src, archive.open("xb") as dst:
                shutil.copyfileobj(src, dst, 1024 * 1024)
            if sha256(archive) != sha256(candidate):
                raise OSError(f"Archive copy mismatch for {platform}")
        results[archive.name] = {"bytes": archive.stat().st_size, "sha256": sha256(archive), "files": actual}
    return results


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[1]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", type=Path, default=root / "build")
    parser.add_argument("--out", type=Path, required=True, help="New or empty output directory")
    options = parser.parse_args()
    print(json.dumps(package(root, options.build, options.out), indent=2))
