#!/usr/bin/env python3
"""Assemble the YourTaich Android runtime bundle.

This script runs on the build host (any OS) and never executes anything from
the archives it reads. It streams the Ubuntu base, Node, the Next.js standalone
server and the two arm64 native npm packages into one rootfs tar.xz, then
extracts PRoot from the Termux packages into jniLibs.

Usage:
    python -I scripts/build-runtime.py

Outputs:
    app/android/app/src/main/assets/runtime/rootfs.tar.xz
    app/android/app/src/main/assets/runtime/manifest.json
    app/android/app/src/main/jniLibs/arm64-v8a/libproot*.so, libtalloc.so,
        libandroid-shmem.so
"""
from __future__ import annotations

import copy
import hashlib
import io
import json
import os
import shutil
import sys
import tarfile
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SERVER = ROOT / "server"
STANDALONE = SERVER / ".next" / "standalone"
APP_ANDROID = ROOT / "app" / "android" / "app" / "src" / "main"
ASSET_OUT = APP_ANDROID / "assets" / "runtime"
JNI_OUT = APP_ANDROID / "jniLibs" / "arm64-v8a"
CACHE = ROOT / "runtime" / "cache"
WORK = ROOT / "runtime" / "work"

UBUNTU_URL = "https://mirrors.huaweicloud.com/ubuntu-cdimage/ubuntu-base/releases/24.04/release/ubuntu-base-24.04.5-base-arm64.tar.gz"
NODE_URL = "https://npmmirror.com/mirrors/node/v24.22.1/node-v24.22.1-linux-arm64.tar.xz"
PROOT_URL = "https://packages.termux.dev/apt/termux-main/pool/main/p/proot/proot_5.1.107.104_aarch64.deb"
TALLOC_URL = "https://packages.termux.dev/apt/termux-main/pool/main/libt/libtalloc/libtalloc_2.5.0_aarch64.deb"
SHMEM_URL = "https://packages.termux.dev/apt/termux-main/pool/main/liba/libandroid-shmem/libandroid-shmem_0.7_aarch64.deb"

NATIVE_PACKAGES = [
    ("@napi-rs/canvas-linux-arm64-gnu", "1.0.9", "https://registry.npmmirror.com/@napi-rs/canvas-linux-arm64-gnu/-/canvas-linux-arm64-gnu-1.0.9.tgz"),
    ("@resvg/resvg-js-linux-arm64-gnu", "2.6.2", "https://registry.npmmirror.com/@resvg/resvg-js-linux-arm64-gnu/-/resvg-js-linux-arm64-gnu-2.6.2.tgz"),
]


def log(msg: str) -> None:
    print(f"[runtime] {msg}", flush=True)


def download(url: str, dest: Path) -> Path:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 0:
        log(f"cached {dest.name} ({dest.stat().st_size // 1_048_576} MiB)")
        return dest
    for attempt in range(1, 4):
        log(f"downloading {url} (attempt {attempt})")
        tmp = dest.with_suffix(dest.suffix + ".part")
        start = time.time()
        total = 0
        done = 0
        try:
            request = urllib.request.Request(url, headers={"User-Agent": "YourTaich-runtime-build/1.0"})
            with urllib.request.urlopen(request, timeout=120) as response, open(tmp, "wb") as out:
                total = int(response.headers.get("Content-Length") or 0)
                while True:
                    chunk = response.read(1 << 20)
                    if not chunk:
                        break
                    out.write(chunk)
                    done += len(chunk)
                    if total and done % (16 << 20) < (1 << 20):
                        pct = done * 100 // total
                        log(f"  {dest.name}: {pct}% ({done // 1_048_576}/{total // 1_048_576} MiB)")
            if total and done != total:
                raise IOError(f"truncated download: {done} of {total} bytes")
            tmp.replace(dest)
            log(f"  done in {time.time() - start:.0f}s ({dest.stat().st_size // 1_048_576} MiB)")
            return dest
        except Exception as exc:
            log(f"  attempt failed: {exc}")
            if tmp.exists():
                tmp.unlink()
            time.sleep(2)
    raise RuntimeError(f"could not download {url}")


class TarWriter:
    def __init__(self, path: Path):
        self.tar = tarfile.open(path, "w:xz", preset=6, format=tarfile.PAX_FORMAT)
        self.uncompressed = 0

    def add_bytes(self, name: str, data: bytes, mode: int = 0o644, mtime: int | None = None) -> None:
        ti = tarfile.TarInfo(name)
        ti.size = len(data)
        ti.mode = mode
        ti.uid = ti.gid = 0
        ti.uname = ti.gname = "root"
        ti.mtime = mtime or int(time.time())
        self.tar.addfile(ti, io.BytesIO(data))
        self.uncompressed += len(data)

    def add_dir(self, name: str, mode: int = 0o755) -> None:
        ti = tarfile.TarInfo(name.rstrip("/") + "/")
        ti.type = tarfile.DIRTYPE
        ti.mode = mode
        ti.uid = ti.gid = 0
        ti.uname = ti.gname = "root"
        ti.mtime = int(time.time())
        self.tar.addfile(ti)
        self.uncompressed += 512

    def add_symlink(self, name: str, target: str) -> None:
        ti = tarfile.TarInfo(name)
        ti.type = tarfile.SYMTYPE
        ti.linkname = target
        ti.mode = 0o777
        ti.uid = ti.gid = 0
        ti.uname = ti.gname = "root"
        ti.mtime = int(time.time())
        self.tar.addfile(ti)
        self.uncompressed += 512

    def copy_from_tar(self, source: tarfile.TarFile, ti: tarfile.TarInfo, name: str) -> None:
        ti = copy.copy(ti)
        ti.pax_headers = {}
        ti.name = name
        ti.uid = ti.gid = 0
        ti.uname = ti.gname = "root"
        if ti.islnk() and ti.linkname:
            ti.linkname = ti.linkname.lstrip("./")
        if ti.isfile():
            data = source.extractfile(ti)  # type: ignore[arg-type]
            if data is None:
                return
            self.tar.addfile(ti, data)
            self.uncompressed += ti.size
        else:
            self.tar.addfile(ti)
            self.uncompressed += 512

    def add_tree(self, source_dir: Path, prefix: str) -> None:
        source_dir = source_dir.resolve()
        for current, dirs, files in os.walk(source_dir):
            rel = Path(current).relative_to(source_dir)
            rel_posix = rel.as_posix()
            target_dir = prefix if rel_posix == "." else f"{prefix}/{rel_posix}"
            self.add_dir(target_dir)
            for name in sorted(files):
                path = Path(current) / name
                target = f"{target_dir}/{name}"
                if path.is_symlink():
                    self.add_symlink(target, os.readlink(path))
                    continue
                mode = 0o755 if os.access(path, os.X_OK) else 0o644
                data = path.read_bytes()
                self.add_bytes(target, data, mode=mode)

    def close(self) -> int:
        self.tar.close()
        return self.uncompressed


def add_node(writer: TarWriter, archive: Path) -> None:
    with tarfile.open(archive, "r:xz") as source:
        members = source.getmembers()
        for ti in members:
            parts = ti.name.split("/", 1)
            if len(parts) < 2 or not parts[1]:
                continue
            inner = parts[1]
            target = f"opt/node/{inner}"
            ti = copy.copy(ti)
            ti.pax_headers = {}
            if ti.islnk() and ti.linkname:
                ti.linkname = ti.linkname.split("/", 1)[-1]
            writer.copy_from_tar(source, ti, target)


def add_npm_package(writer: TarWriter, archive: Path, package: str) -> None:
    target_root = f"opt/yourtaich/app/node_modules/{package}"
    with tarfile.open(archive, "r:gz") as source:
        for ti in source.getmembers():
            parts = ti.name.split("/", 1)
            if len(parts) < 2 or not parts[1]:
                continue
            writer.copy_from_tar(source, ti, f"{target_root}/{parts[1]}")


def parse_ar(path: Path) -> dict[str, bytes]:
    """Minimal Debian .deb (ar) reader."""
    data = path.read_bytes()
    if not data.startswith(b"!<arch>\n"):
        raise ValueError("not an ar archive")
    offset = 8
    members: dict[str, bytes] = {}
    while offset + 60 <= len(data):
        header = data[offset:offset + 60]
        name = header[:16].decode("utf-8", "replace").strip().rstrip("/")
        size = int(header[48:58].decode("ascii").strip())
        offset += 60
        members[name] = data[offset:offset + size]
        offset += size
        if offset % 2:
            offset += 1
    return members


def deb_data_tar(path: Path) -> tarfile.TarFile:
    members = parse_ar(path)
    for name, payload in members.items():
        if not name.startswith("data.tar"):
            continue
        suffix = name.split(".tar", 1)[1]
        modes = {".xz": "r:xz", ".gz": "r:gz", ".zst": "r:zst", "": "r:"}
        mode = modes.get(suffix)
        if mode is None:
            raise ValueError(f"unsupported deb compression: {name}")
        return tarfile.open(fileobj=io.BytesIO(payload), mode=mode)  # type: ignore[arg-type]
    raise ValueError(f"no data.tar member in {path}")


def extract_proot() -> None:
    JNI_OUT.mkdir(parents=True, exist_ok=True)
    temproot = "data/data/com.termux/files/usr"

    with deb_data_tar(download(PROOT_URL, CACHE / "proot.deb")) as tar:
        names = {m.name.lstrip("./"): m for m in tar.getmembers()}
        proot_name = f"{temproot}/bin/proot"
        loader_name = f"{temproot}/libexec/proot/loader"
        proot = tar.extractfile(names[proot_name]).read()  # type: ignore[union-attr]
        loader = tar.extractfile(names[loader_name]).read()  # type: ignore[union-attr]
    (JNI_OUT / "libproot.so").write_bytes(patch_talloc(proot))
    (JNI_OUT / "libproot-loader.so").write_bytes(loader)

    with deb_data_tar(download(TALLOC_URL, CACHE / "libtalloc.deb")) as tar:
        target = None
        for member in tar.getmembers():
            if member.isfile() and "/libtalloc.so.2." in member.name.lstrip("./"):
                target = member
            elif member.issym() and member.name.lstrip("./").endswith("/libtalloc.so"):
                # The real payload is the versioned file above.
                pass
        if target is None:
            raise ValueError("libtalloc.so.2 payload not found")
        (JNI_OUT / "libtalloc.so").write_bytes(tar.extractfile(target).read())  # type: ignore[arg-type]

    with deb_data_tar(download(SHMEM_URL, CACHE / "libandroid-shmem.deb")) as tar:
        target = None
        for member in tar.getmembers():
            if member.isfile() and member.name.lstrip("./").endswith("/libandroid-shmem.so"):
                target = member
        if target is None:
            raise ValueError("libandroid-shmem.so payload not found")
        (JNI_OUT / "libandroid-shmem.so").write_bytes(tar.extractfile(target).read())  # type: ignore[arg-type]

    log("PRoot, loader, talloc and android-shmem staged in jniLibs")


def patch_talloc(binary: bytes) -> bytes:
    old = b"libtalloc.so.2\x00"
    new = b"libtalloc.so\x00\x00\x00"
    if old not in binary:
        log("warning: libtalloc.so.2 DT_NEEDED not found; leaving proot unchanged")
        return binary
    return binary.replace(old, new)


def main() -> int:
    if not (STANDALONE / "server.js").is_file():
        log("missing server/.next/standalone/server.js — run `npm run build` then `node scripts/build-server.mjs` first")
        return 2

    pkg = json.loads((SERVER / "package.json").read_text(encoding="utf-8"))
    app_version = pkg.get("version", "0.8.0")
    runtime_version = f"yourtaich-{app_version}-r4"

    CACHE.mkdir(parents=True, exist_ok=True)
    WORK.mkdir(parents=True, exist_ok=True)
    ASSET_OUT.mkdir(parents=True, exist_ok=True)

    ubuntu = download(UBUNTU_URL, CACHE / "ubuntu-base.tar.gz")
    node = download(NODE_URL, CACHE / "node.tar.xz")
    npm_archives = [(name, download(url, CACHE / f"{name.split('/')[-1]}.tgz")) for name, _, url in NATIVE_PACKAGES]

    log("assembling rootfs (this takes a few minutes)…")
    out_path = WORK / "rootfs.tar.xz"
    if out_path.exists():
        out_path.unlink()
    writer = TarWriter(out_path)

    with tarfile.open(ubuntu, "r:gz") as tar:
        for ti in tar.getmembers():
            name = ti.name.lstrip("./")
            if not name:
                continue
            writer.copy_from_tar(tar, ti, name)

    log("  adding Node.js 24 arm64")
    add_node(writer, node)

    log("  adding the YourTaich server (Next.js standalone)")
    writer.add_tree(STANDALONE, "opt/yourtaich/app")

    builtin_plugins = ROOT / "builtin-plugins"
    if builtin_plugins.is_dir():
        for plugin in sorted(builtin_plugins.iterdir()):
            if plugin.is_dir() and (plugin / "dist" / "manifest.json").is_file():
                log(f"  adding built-in plugin {plugin.name}")
                writer.add_tree(plugin, f"opt/yourtaich/builtin-plugins/{plugin.name}")

    for name, archive in npm_archives:
        log(f"  adding native package {name}")
        add_npm_package(writer, archive, name)

    log("  writing runtime defaults")
    writer.add_dir("opt/yourtaich")
    writer.add_dir("opt/yourtaich/licenses")
    license_text = (SERVER / "LICENSE").read_bytes()
    writer.add_bytes("opt/yourtaich/licenses/LearnHarness-AGPL-3.0.txt", license_text)
    writer.add_bytes(
        "opt/yourtaich/NOTICE.txt",
        b"""YourTaich is a mobile port of LearnHarness.
LearnHarness: Copyright Amos Blomqvist and contributors, AGPL-3.0-only.
YourTaich modifications: Copyright YourTaich contributors, AGPL-3.0-only.
The corresponding source for this runtime is the YourTaich repository.
PRoot is GPL-2.0; its source is https://github.com/termux/proot.
Ubuntu packages retain their own licenses under /usr/share/doc.
""",
    )
    writer.add_bytes(
        "etc/yourtaich/runtime.json",
        json.dumps(
            {
                "runtimeVersion": runtime_version,
                "appVersion": app_version,
                "abi": "arm64-v8a",
                "nodeVersion": "24.22.1",
                "ubuntuVersion": "24.04.5",
                "prootVersion": "5.1.107.104",
            },
            indent=2,
        ).encode(),
    )
    writer.add_bytes("etc/resolv.conf", b"nameserver 1.1.1.1\nnameserver 223.5.5.5\nnameserver 8.8.8.8\n")
    writer.add_bytes("etc/hosts", b"127.0.0.1 localhost\n::1 localhost\n")
    writer.add_bytes(
        "etc/profile.d/yourtaich.sh",
        b"""export PATH=/opt/node/bin:/usr/local/bin:$PATH
export YOURTAICH_HOME=/root/.yourtaich
export LH_DATA_DIR=/root/.yourtaich/data
export LH_AUTH_FILE=/root/.yourtaich/auth.json
export LANG=C.UTF-8
""",
        0o755,
    )
    writer.add_bytes(
        "usr/local/bin/yourtaich",
        b"""#!/bin/sh
exec /opt/node/bin/node /opt/yourtaich/app/server.js "$@"
""",
        0o755,
    )
    for tool, target in (("node", "/opt/node/bin/node"), ("npm", "/opt/node/bin/npm"), ("npx", "/opt/node/bin/npx")):
        writer.add_bytes(
            f"usr/local/bin/{tool}",
            f'#!/bin/sh\nexec {target} "$@"\n'.encode(),
            0o755,
        )
    for directory in (
        "root/.yourtaich/data",
        "root/.yourtaich/logs",
        "root/.yourtaich/plugins",
        "root/workspace",
        "root/.l2s",
        "var/lib/yourtaich/shm",
        "var/lib/yourtaich/empty",
    ):
        writer.add_dir(directory)
    writer.add_bytes("root/.yourtaich/auth.json", b"{}", 0o600)

    uncompressed = writer.close()
    size = out_path.stat().st_size
    digest = hashlib.sha256(out_path.read_bytes()).hexdigest()
    log(f"rootfs: {size / 1_048_576:.0f} MiB compressed, {uncompressed / 1_048_576:.0f} MiB uncompressed")

    final_archive = ASSET_OUT / "rootfs.tar.xz"
    shutil.move(out_path, final_archive)
    manifest = {
        "schema": 1,
        "version": runtime_version,
        "abi": "arm64-v8a",
        "archive": "rootfs.tar.xz",
        "sha256": digest,
        "bytes": size,
        "uncompressedBytes": uncompressed,
    }
    (ASSET_OUT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    log(f"manifest written: {ASSET_OUT / 'manifest.json'}")

    extract_proot()
    log("done")
    return 0


if __name__ == "__main__":
    sys.exit(main())
