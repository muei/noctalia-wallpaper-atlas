"""Run the real trash helper with a fake gio; never touch the user's trash."""
from pathlib import Path
import os
import subprocess
import tempfile

helper = Path(__file__).resolve().parents[1] / "scripts/trash-image.sh"
with tempfile.TemporaryDirectory(prefix="atlas-trash-test-", dir="/tmp/opencode") as temporary:
    root = Path(temporary)
    images = root / "images with spaces"
    images.mkdir()
    fake_bin = root / "bin"
    fake_bin.mkdir()
    gio = fake_bin / "gio"
    gio.write_text('#!/bin/sh\nprintf "%s\\n" "$@" > "$GIO_TEST_LOG"\nexit "${GIO_TEST_EXIT:-0}"\n')
    gio.chmod(0o700)
    log = root / "gio.log"
    env = dict(os.environ, PATH=f"{fake_bin}:{os.environ['PATH']}", GIO_TEST_LOG=str(log))

    def run(image, *active, exit_code="0"):
        if log.exists():
            log.unlink()
        return subprocess.run(
            ["sh", str(helper), str(images), str(image), *map(str, active)],
            env=dict(env, GIO_TEST_EXIT=exit_code), capture_output=True,
        ).returncode

    image = images / "bing-OHR.Safe_EN-US123.jpg"
    image.write_bytes(b"test image")
    assert run(image) == 0
    assert log.read_text().splitlines() == ["trash", "--", str(image)]
    assert image.exists()  # fake gio never deletes
    assert run(image, image) != 0 and not log.exists()
    active_alias = root / "active.jpg"
    active_alias.symlink_to(image)
    assert run(image, active_alias) != 0 and not log.exists()
    outside = root / "bing-OHR.Outside.jpg"
    outside.write_bytes(b"outside")
    assert run(outside) != 0 and not log.exists()
    symlink = images / "bing-OHR.Link.jpg"
    symlink.symlink_to(outside)
    assert run(symlink) != 0 and outside.exists() and not log.exists()
    assert run(images) != 0 and not log.exists()
    assert run(image, exit_code="1") != 0 and image.exists()
    ordinary = images / "holiday.webp"
    ordinary.write_bytes(b"ordinary image")
    assert run(ordinary) == 0
    unsupported = images / "notes.txt"
    unsupported.write_text("not an image")
    assert run(unsupported) != 0 and not log.exists()
    nested = images / "nested"
    nested.mkdir()
    nested_image = nested / "hidden.jpg"
    nested_image.write_bytes(b"nested")
    assert run(nested_image) == 0
    (images / "empty.png").touch()
    scanner = helper.with_name("list-local.sh")
    result = subprocess.run(["sh", str(scanner), str(images)], capture_output=True)
    assert result.returncode == 0
    fields = result.stdout.split(b"\0")[:-1]
    records = list(zip(fields[::2], fields[1::2]))
    names = {Path(os.fsdecode(path)).name for kind, path in records if kind == b"image"}
    assert names == {image.name, ordinary.name}
    assert (b"folder", os.fsencode(str(nested))) in records
    result = subprocess.run(["sh", str(scanner), str(images), str(nested)], capture_output=True)
    assert result.returncode == 0 and os.fsencode(str(nested_image)) in result.stdout
    result = subprocess.run(["sh", str(scanner), str(images), str(root)], capture_output=True)
    assert result.returncode != 0
    odd = images / "quote' and\nnewline.PNG"
    odd.write_bytes(b"odd name")
    result = subprocess.run(["sh", str(scanner), str(images)], capture_output=True)
    assert os.fsencode(str(odd)) in result.stdout.split(b"\0")
    empty = root / "empty directory"
    empty.mkdir()
    result = subprocess.run(["sh", str(scanner), str(empty)], capture_output=True)
    assert result.returncode == 0 and b"image\0" not in result.stdout and b"folder\0" not in result.stdout
    print("PASS: trash helper containment, symlinks, active-wallpaper aliases, safe argv, failure without deletion")
    print("PASS: local scanner lists folders, confines navigation, skips symlinks/non-images/empty files and handles unusual names")
