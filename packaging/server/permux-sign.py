#!/usr/bin/env python3
"""Signs and publishes the Permux repository. Runs on the web server, the only machine that has the private key.

  permux-sign.py key       creates the key the first time, then shows the public one
  permux-sign.py publish   checks incoming/, signs it and puts it in repo/ (tools/upload_finish.sh does it)
  permux-sign.py check     checks repo/ and its signature as apt does
  permux-sign.py backup    writes the key to a file protected by its password, to keep somewhere else

Everything secret is in ~/SECRETS: the password of the key (termuxdepo.txt) and the key itself (permux-gnupg). Without them
nothing can be signed any more, and the machines that use this repository only accept this key: keep a copy elsewhere.
"""
import hashlib
import os
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

OWNER, EMAIL = "CRYPTDEV", "me@eletrix.fr"
SECRETS = Path.home() / "SECRETS"
PASSWORD, KEYS = SECRETS / "termuxdepo.txt", SECRETS / "permux-gnupg"
HERE = Path(__file__).resolve().parent
INCOMING, REPO = HERE / "incoming", HERE / "repo"
DIST, INDEX = "dists/trixie", "main/binary-arm64"
PUBLIC = "permux-archive-keyring.asc"


def die(text):
    sys.exit(f"permux-sign: {text}")


def gpg(*args, **options):
    command = ["gpg", "--homedir", str(KEYS), "--batch", "--yes", "--quiet", "--no-tty", "--pinentry-mode", "loopback",
               "--passphrase-file", str(PASSWORD), *map(str, args)]
    return subprocess.run(command, check=True, capture_output=True, text=True, **options).stdout


def fingerprint():
    if not KEYS.is_dir():
        return None
    found = re.search(r"^sec:.*?^fpr:+([0-9A-F]+):", gpg("--with-colons", "--list-secret-keys", f"<{EMAIL}>") if any(
        KEYS.glob("private-keys-v1.d/*.key")) else "", re.M | re.S)
    return found and found[1]


def create_key():
    for folder in (SECRETS, KEYS):
        folder.mkdir(mode=0o700, exist_ok=True)
        folder.chmod(0o700)
    if not PASSWORD.exists():
        with open(os.open(PASSWORD, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w") as f:
            f.write(secrets.token_urlsafe(32) + "\n")
        print(f"password written to {PASSWORD}")
    PASSWORD.chmod(0o600)
    if not fingerprint():
        gpg("--quick-generate-key", f"{OWNER} <{EMAIL}>", "ed25519", "sign", "never")
        print("key created")


def public_key():
    return gpg("--armor", "--export-options", "export-minimal", "--export", fingerprint())


def digest(path):
    with open(path, "rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def check_files(root):
    """Every file named by the index is there, with the content the index gives"""
    release = (root / DIST / "Release").read_text()
    files = [(root / DIST / name, sha) for sha, name in re.findall(r"^ ([0-9a-f]{64}) +\d+ (\S+)$", release, re.M)]
    packages = (root / DIST / INDEX / "Packages").read_text()
    debs = re.findall(r"^Filename: (\S+)$", packages, re.M)
    sums = re.findall(r"^SHA256: ([0-9a-f]{64})$", packages, re.M)
    if not files or not debs or len(debs) != len(sums):
        die("the index is empty or damaged")
    for path, sha in files + [(root / name, sha) for name, sha in zip(debs, sums)]:
        if not path.is_file() or digest(path) != sha:
            die(f"{path.relative_to(root)} is missing or does not match the index: nothing was published")
    return debs


def check_signature(root):
    """With the program apt uses when it is there"""
    with open(root / DIST / "InRelease", "rb") as f:
        text = f.read()
    if shutil.which("sqv"):
        with tempfile.TemporaryDirectory() as folder:       # it only writes to a file that does not exist yet
            command = ["sqv", "--keyring", root / PUBLIC, "--cleartext", "--output", Path(folder) / "text", root / DIST / "InRelease"]
            signed = subprocess.run(command, capture_output=True)
        if signed.returncode:       # an older sqv: the detached signature
            command = ["sqv", "--keyring", root / PUBLIC, root / DIST / "Release.gpg", root / DIST / "Release"]
            signed = subprocess.run(command, capture_output=True)
        if signed.returncode:
            die(f"bad signature: {signed.stderr.decode()}")
    if (root / DIST / "Release").read_bytes().strip() not in text.replace(b"\n- ", b"\n"):
        die("InRelease and Release differ")


def put(source, target):
    """The new file replaces the old one in one step: nobody can download half of it"""
    target.parent.mkdir(parents=True, exist_ok=True)
    part = target.with_name(target.name + ".part")
    shutil.copyfile(source, part)
    part.chmod(0o644)
    shutil.copystat(source, part)
    os.replace(part, target)


def publish():
    if not (INCOMING / DIST / "Release").is_file():
        die(f"nothing in {INCOMING}")
    key = fingerprint() or die("no key yet: permux-sign.py key")
    debs = check_files(INCOMING)
    for name in debs:
        old = REPO / name
        if old.exists() and digest(old) != digest(INCOMING / name):
            die(f"{name} is already published with another content: a change needs a new version")
    release = INCOMING / DIST / "Release"
    gpg("--local-user", key, "--clear-sign", "--output", release.with_name("InRelease"), release)
    gpg("--local-user", key, "--armor", "--detach-sign", "--output", release.with_name("Release.gpg"), release)
    (INCOMING / PUBLIC).write_text(public_key())
    check_signature(INCOMING)
    # Packages first and the signed index last: whoever is downloading at this moment always finds what the index names
    files = [p.relative_to(INCOMING) for p in INCOMING.rglob("*") if p.is_file()]
    last = ["Packages", "Release", "Release.gpg", "InRelease"]
    files.sort(key=lambda p: (p.parts[0] == "dists" and "by-hash" not in p.parts, last.index(p.name) if p.name in last else 0, str(p)))
    for name in files:
        if not (REPO / name).exists() or digest(REPO / name) != digest(INCOMING / name):
            put(INCOMING / name, REPO / name)
    # Old packages go; old indexes stay a week for those who have just read the previous one
    for old in [p for p in REPO.rglob("*") if p.is_file() and p.relative_to(REPO) not in files]:
        if "by-hash" not in old.parts or time.time() - old.stat().st_mtime > 7 * 86400:
            old.unlink()
    shutil.rmtree(INCOMING)
    print(f"published and signed by {key}: {len(debs)} packages")


def main():
    what = sys.argv[1] if len(sys.argv) == 2 else ""
    os.umask(0o022)
    if what == "key":
        create_key()
        print(f"key {fingerprint()}  {OWNER} <{EMAIL}>\n{public_key()}", end="")
    elif what == "publish":
        publish()
    elif what == "check":
        print(f"{len(check_files(REPO))} packages")
        check_signature(REPO)
        print("signature ok")
    elif what == "backup":
        target = Path.home() / "permux-key-backup.asc"
        text = gpg("--armor", "--export-secret-keys", fingerprint() or die("no key yet"))
        with open(os.open(target, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
            f.write(text)
        print(f"{target}: move it off this machine, with the password that is in {PASSWORD}")
    else:
        print(__doc__.strip())
        sys.exit(2)


try:
    main()
except subprocess.CalledProcessError as error:
    die(f"gpg failed: {error.stderr.strip()}")