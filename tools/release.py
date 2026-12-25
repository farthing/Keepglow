"""Builds the zip that goes to CurseForge, and prints the changelog for the upload form.

    python tools\\release.py                      build dist\\Keepglow-<version>.zip
    python tools\\release.py --notes              print this version's section of CHANGELOG.md
    python tools\\release.py --notes --since 0.3.0
                                                 the same, when versions were skipped: every
                                                 section after 0.3.0

The version is the one in Keepglow.toc. The zip holds the Keepglow folder, as the game wants
it, with the licence beside the files, and nothing else. The file is uploaded by hand through
CurseForge's own form (authors.curseforge.com), where the game versions it is for are ticked:
the TOC's "## Interface:" line lists them (see GAMES below for which number is which).

From KeepBug's tools\\release.py (same author, MIT).
"""
import argparse
import re
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NAME = "Keepglow"
ADDON = ROOT / NAME
TOC = ADDON / (NAME + ".toc")
NOT_SHIPPED = {".ogg", ".mp3", ".wav", ".zip", ".png", ".jpg"}
# The clients an interface number stands for (its first digits): for the reminder printed
# after a build, so the right boxes are ticked in the upload form
GAMES = {"1": "Classic Era", "2": "The Burning Crusade Classic (Anniversary)", "3": "Wrath of the Lich King Classic",
         "4": "Cataclysm Classic", "5": "Mists of Pandaria Classic", "16": "Forever"}


def toc_field(name):
    match = re.search(r"^## %s:[ \t]*(.+?)[ \t]*$" % re.escape(name), TOC.read_text(encoding="utf-8"), re.M)
    return match.group(1) if match else None


def game_versions():
    """["16001", "11509"] -> [("1.60.1", "Forever"), ("1.15.9", "Classic Era")]"""
    out = []
    for number in re.split(r"[,\s]+", toc_field("Interface") or ""):
        if not number:
            continue
        major = number[:-4]
        version = "%d.%d.%d" % (int(major), int(number[-4:-2]), int(number[-2:]))
        game = GAMES.get("16" if number.startswith("16") and len(number) == 5 else major, "the main game")
        out.append((version, game))
    return out


def build(version):
    out = ROOT / "dist" / ("Keepglow-%s.zip" % version)
    out.parent.mkdir(exist_ok=True)
    files = sorted(p for p in ADDON.rglob("*") if p.is_file())
    for path in files:
        if path.suffix.lower() in NOT_SHIPPED:
            sys.exit("Not building: %s does not belong in the addon folder." % path.relative_to(ROOT))
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as archive:
        for path in files:
            archive.write(path, NAME + "/" + path.relative_to(ADDON).as_posix())
        archive.write(ROOT / "LICENSE", NAME + "/LICENSE.txt")
        archive.write(ROOT / "CREDITS.md", NAME + "/CREDITS.txt")
    with zipfile.ZipFile(out) as archive:
        names = archive.namelist()
    if "%s/%s.toc" % (NAME, NAME) not in names or any(n.split("/")[0] != NAME or "\\" in n for n in names):
        sys.exit("The zip is not laid out as CurseForge wants it.")
    print("built %s  (%d files, %d KB)" % (out.relative_to(ROOT), len(names), out.stat().st_size // 1024))
    print("for: " + "; ".join("%s (%s)" % (game, number) for number, game in game_versions()))
    return out


def changelog(version, since=None):
    """The section of this version. With since, every section newer than that version as well,
    each under its own heading: for an upload that follows versions which never went up."""
    path = ROOT / "CHANGELOG.md"
    text = path.read_text(encoding="utf-8") if path.exists() else ""
    sections = [(m.group(1), m.group(2).strip())
                for m in re.finditer(r"^## (\S+)[^\n]*\n(.*?)(?=^## |\Z)", text, re.M | re.S)]
    names = [name for name, _ in sections]
    if version not in names or not dict(sections)[version]:
        sys.exit("CHANGELOG.md has no section '## %s': write what changed for players first." % version)
    if not since:
        return dict(sections)[version]
    if since not in names or names.index(since) < names.index(version):
        sys.exit("--since %s: CHANGELOG.md has no such section below '## %s'." % (since, version))
    covered = sections[names.index(version):names.index(since)]
    return "\n\n".join("## %s\n\n%s" % section for section in covered)


def main():
    parser = argparse.ArgumentParser(description="Build the CurseForge zip, or print its changelog with --notes")
    parser.add_argument("--since", metavar="VERSION",
                        help="the last version that is on CurseForge: the changelog then covers every version after it")
    parser.add_argument("--notes", action="store_true",
                        help="only print the changelog (to paste into the site's upload form)")
    arguments = parser.parse_args()

    version = toc_field("Version")
    if arguments.notes:
        sys.stdout.buffer.write((changelog(version, arguments.since) + "\n").encode("utf-8"))
        return
    changelog(version)  # (no zip for a version nothing was written about)
    build(version)


if __name__ == "__main__":
    main()
