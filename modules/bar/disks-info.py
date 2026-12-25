#!/usr/bin/env python3
"""Lista los discos reales montados con su espacio ocupado y libre en JSON.

Filtra sistemas de archivos virtuales, dispositivos loop y subvolúmenes Btrfs
duplicados del mismo dispositivo físico (conserva el punto de montaje más corto).
"""

from __future__ import annotations

import json
import os
import subprocess
import sys

EXCLUDED_FSTYPES = {
    "tmpfs",
    "devtmpfs",
    "squashfs",
    "overlay",
    "efivarfs",
    "tracefs",
    "proc",
    "sysfs",
    "devpts",
    "cgroup",
    "cgroup2",
    "debugfs",
    "securityfs",
    "fusectl",
    "configfs",
    "pstore",
    "mqueue",
    "hugetlbfs",
    "ramfs",
    "autofs",
    "fuse.portal",
    "fuse.gvfsd-fuse",
}

EXCLUDED_MOUNTS = {"/boot", "/boot/efi", "/efi"}


def read_labels() -> dict[str, str]:
    """Obtiene etiquetas de partición vía lsblk si está disponible."""
    labels: dict[str, str] = {}
    try:
        proc = subprocess.run(
            ["lsblk", "-P", "-o", "PATH,LABEL"],
            capture_output=True,
            text=True,
            timeout=5,
            check=False,
        )
    except OSError:
        return labels

    if proc.returncode != 0:
        return labels

    for line in proc.stdout.splitlines():
        path = ""
        label = ""
        for token in line.split('" '):
            token = token.strip().rstrip('"')
            if token.startswith('PATH="'):
                path = token[6:]
            elif token.startswith('LABEL="'):
                label = token[7:]
        if path and label:
            labels[path] = label
    return labels


def read_disks() -> dict[str, object]:
    """Consulta df -B1 y devuelve un resumen deduplicado por dispositivo."""
    try:
        proc = subprocess.run(
            [
                "df",
                "-B1",
                "--output=source,fstype,size,used,avail,pcent,target",
            ],
            capture_output=True,
            text=True,
            timeout=5,
            check=False,
        )
    except OSError:
        return {
            "overallPercent": 0,
            "totalSize": 0,
            "totalUsed": 0,
            "totalAvail": 0,
            "disks": [],
        }

    labels = read_labels()
    by_device: dict[str, dict[str, object]] = {}

    for line in proc.stdout.splitlines()[1:]:
        parts = line.split(None, 6)
        if len(parts) < 7:
            continue
        source, fstype, size_s, used_s, avail_s, pcent_s, target = parts
        if not source.startswith("/dev/"):
            continue
        if source.startswith("/dev/loop") or source.startswith("/dev/zram"):
            continue
        if fstype in EXCLUDED_FSTYPES:
            continue
        if target in EXCLUDED_MOUNTS:
            continue
        try:
            size = int(size_s)
            used = int(used_s)
            avail = int(avail_s)
        except ValueError:
            continue
        if size <= 0:
            continue
        pcent_clean = pcent_s.rstrip("%")
        try:
            percent = max(0, min(100, int(pcent_clean)))
        except ValueError:
            percent = max(0, min(100, round(used * 100 / size)))

        # Múltiples subvolúmenes Btrfs comparten el mismo /dev/sdXN: nos
        # quedamos con el punto de montaje más corto (p. ej. "/" antes que "/home").
        existing = by_device.get(source)
        if existing is not None and len(str(existing["mount"])) <= len(target):
            continue

        if target == "/":
            label = f"{labels[source]} (/)" if source in labels else "Sistema (/)"
        else:
            label = labels.get(source) or os.path.basename(target.rstrip("/")) or target

        by_device[source] = {
            "device": source,
            "label": label,
            "mount": target,
            "fstype": fstype,
            "size": size,
            "used": used,
            "avail": avail,
            "percent": percent,
        }

    disks = sorted(
        by_device.values(),
        key=lambda d: (0 if d["mount"] == "/" else 1, str(d["label"]).lower()),
    )

    total_size = sum(int(d["size"]) for d in disks)
    total_used = sum(int(d["used"]) for d in disks)
    total_avail = sum(int(d["avail"]) for d in disks)
    denom = total_used + total_avail
    overall = round(total_used * 100 / denom) if denom > 0 else 0

    return {
        "overallPercent": max(0, min(100, overall)),
        "totalSize": total_size,
        "totalUsed": total_used,
        "totalAvail": total_avail,
        "disks": disks,
    }


def main() -> int:
    json.dump(read_disks(), sys.stdout, ensure_ascii=False)
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
