#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(git -C "$SCRIPT_DIR/.." rev-parse --show-toplevel)"
export APO2_PACKAGE_ROOT="$REPO_ROOT"

exec python3 - "$@" <<'PY'
import hashlib
import io
import os
from pathlib import Path, PurePosixPath
import stat
import subprocess
import sys
import tarfile
import tempfile
import zipfile
from datetime import datetime, timezone

root = Path(os.environ["APO2_PACKAGE_ROOT"]).resolve()
if len(sys.argv) > 2:
    raise SystemExit("Uso: scripts/package-source.sh [arquivo.zip]")

if len(sys.argv) == 2:
    requested = Path(sys.argv[1]).expanduser()
    output = (Path.cwd() / requested).resolve() if not requested.is_absolute() else requested.resolve()
else:
    output = (root.parent / "apo2-source.zip").resolve()

if output.suffix.lower() != ".zip":
    raise SystemExit("O arquivo de saída deve usar a extensão .zip")
try:
    output.relative_to(root)
except ValueError:
    pass
else:
    raise SystemExit("O ZIP deve ser salvo fora da pasta do repositório")

status = subprocess.check_output(
    ["git", "status", "--porcelain=v1", "--untracked-files=all"],
    cwd=root,
    text=True,
)
if status.strip():
    raise SystemExit("O repositório precisa estar limpo; faça commit ou remova alterações antes de empacotar")

commit = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root, text=True).strip()
commit_epoch = int(subprocess.check_output(
    ["git", "show", "-s", "--format=%ct", commit], cwd=root, text=True
).strip())
commit_time = datetime.fromtimestamp(commit_epoch, timezone.utc)
zip_time = (
    max(1980, commit_time.year), commit_time.month, commit_time.day,
    commit_time.hour, commit_time.minute, (commit_time.second // 2) * 2,
)
archive = subprocess.run(
    ["git", "archive", "--format=tar", commit],
    cwd=root,
    check=True,
    stdout=subprocess.PIPE,
    stderr=subprocess.PIPE,
).stdout

blocked_dirs = {
    ".git", "node_modules", "build", "dist", "target", "__pycache__",
    ".venv", "venv", ".idea", ".vscode",
}
blocked_names = {
    ".env", ".npmrc", "id_rsa", "id_ed25519", "credentials.json",
    "secrets.json",
}
blocked_suffixes = {
    ".jar", ".war", ".class", ".pyc", ".pem", ".key", ".p12",
    ".pfx", ".zip", ".tar", ".tgz", ".gz", ".sqlite", ".db",
    ".dump", ".backup", ".log",
}

def is_excluded(path: PurePosixPath) -> bool:
    parts = [part.lower() for part in path.parts]
    name = parts[-1]
    if any(part in blocked_dirs for part in parts):
        return True
    if any(part == "projetoexemplo" or part.startswith("ztf") for part in parts):
        return True
    if (
        name in blocked_names
        or name.startswith(".env.")
        or "secret" in name
        or "credential" in name
    ):
        return True
    return Path(name).suffix.lower() in blocked_suffixes

output.parent.mkdir(parents=True, exist_ok=True)
fd, temporary_name = tempfile.mkstemp(prefix=f".{output.name}.", suffix=".tmp", dir=output.parent)
os.close(fd)

included = 0
excluded = 0
try:
    with tarfile.open(fileobj=io.BytesIO(archive), mode="r:") as source:
        members = sorted(source.getmembers(), key=lambda item: item.name)
        with zipfile.ZipFile(
            temporary_name,
            mode="w",
            compression=zipfile.ZIP_DEFLATED,
            compresslevel=9,
            strict_timestamps=True,
        ) as package:
            for member in members:
                rel = PurePosixPath(member.name)
                if rel.is_absolute() or ".." in rel.parts or not rel.parts:
                    raise SystemExit(f"Caminho inválido no Git: {member.name}")
                if not member.isfile() or is_excluded(rel):
                    excluded += 1
                    continue
                stream = source.extractfile(member)
                if stream is None:
                    raise SystemExit(f"Não foi possível ler o arquivo rastreado: {member.name}")
                info = zipfile.ZipInfo(f"apo2/{rel.as_posix()}", date_time=zip_time)
                info.create_system = 3
                info.compress_type = zipfile.ZIP_DEFLATED
                info.external_attr = (stat.S_IFREG | (member.mode & 0o777)) << 16
                package.writestr(info, stream.read(), compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
                included += 1

    if included == 0:
        raise SystemExit("Nenhum arquivo-fonte foi encontrado no snapshot")
    with zipfile.ZipFile(temporary_name, mode="r") as package:
        corrupt = package.testzip()
        if corrupt:
            raise SystemExit(f"Falha de CRC no ZIP: {corrupt}")
        names = package.namelist()
        for name in names:
            rel = PurePosixPath(name).relative_to("apo2")
            if is_excluded(rel):
                raise SystemExit(f"Arquivo proibido encontrado no ZIP: {name}")
    os.replace(temporary_name, output)
except BaseException:
    try:
        os.unlink(temporary_name)
    except FileNotFoundError:
        pass
    raise

sha256 = hashlib.sha256(output.read_bytes()).hexdigest()
print(f"Snapshot Git: {commit}")
print(f"Arquivos incluídos: {included}; entradas excluídas: {excluded}")
print(f"ZIP validado: {output} ({output.stat().st_size} bytes)")
print(f"SHA-256: {sha256}")
PY
