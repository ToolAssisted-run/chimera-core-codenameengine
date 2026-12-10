#!/usr/bin/env python3
"""Writes the player's notes of songs, read from a Codename Engine assets zip
(or a zip of a release's whole folder), as the lines run-wbx's --autoplay
plays: "SONG TIME LEN LANE", SONG counting from 1 in the order given.

usage: chart-notes.py <assets.zip> <difficulty> <song> [<song> ...] > notes.txt

It reads the charts only as data. Both chart formats are read: Codename
Engine's ("strumLines": the player's is the one of type 1) and the older
Friday Night Funkin' one ("song": sections whose "mustHitSection" says whose
lanes 0-3 are). Run it with python3 -I.
"""
import json
import re
import sys
import zipfile


def assets_root(z):
    """The folder holding songs/: "" or "assets/" or deeper."""
    for n in z.namelist():
        m = re.match(r"^(.*?)songs/[^/]+/charts/", n)
        if m:
            return m.group(1)
    sys.exit("no songs in the zip")


def chart_file(z, root, song, diff):
    want = f"{root}songs/{song}/charts/{diff}.json".lower()
    for n in z.namelist():
        if n.lower() == want:
            return n
    sys.exit(f"no chart {want}")


def player_notes(chart):
    """(time, length, lane) of the player's notes."""
    out = []
    if "strumLines" in chart:
        for sl in chart["strumLines"]:
            if sl.get("type") == 1:
                out += [(n["time"], n.get("sLen", 0), n["id"] % 4) for n in sl["notes"]]
    else:
        for sec in chart["song"]["notes"]:
            must = sec.get("mustHitSection", True)
            for n in sec.get("sectionNotes", []):
                t, lane, length = n[0], int(n[1]), n[2]
                if lane < 0:
                    continue  # an event, not a note
                if (lane < 4) == must:
                    out.append((t, length, lane % 4))
    return sorted(out)


def main():
    path, diff, songs = sys.argv[1], sys.argv[2], sys.argv[3:]
    z = zipfile.ZipFile(path)
    root = assets_root(z)
    for i, song in enumerate(songs, 1):
        notes = player_notes(json.loads(z.read(chart_file(z, root, song, diff))))
        print(f"# {song} {diff}: {len(notes)} notes", file=sys.stderr)
        for t, length, lane in notes:
            print(f"{i} {t:.3f} {length:.3f} {lane}")


if __name__ == "__main__":
    main()
