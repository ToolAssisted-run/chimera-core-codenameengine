#!/usr/bin/env python3
"""make-placeholder-assets.py <out.zip>

A placeholder for a Codename Engine release's assets folder, made from
nothing: every picture is drawn here (coloured boxes with their names on
them), every sound is a tone made here, the font is DejaVu Sans Mono (free to
redistribute), and the data files are written here. It holds none of Friday
Night Funkin's art, music or charts. It is what the test scripts and CI run
the core on, since the real assets may not be distributed.

It has what the engine reads to start and show its title screen and its
menus, and one song ("test") to play: a chart, an instrumental and a voice
track, the characters and the stage the chart names.

Needs Pillow, and ffmpeg with libvorbis for the sounds. The zip is the same
bytes every time for the same tools (fixed order, fixed times).
"""
import io
import json
import os
import subprocess
import sys
import tempfile
import zipfile

from PIL import Image, ImageDraw, ImageFont

FONT_PATHS = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
    "/usr/share/fonts/TTF/DejaVuSansMono.ttf",
]

files = {}  # path inside assets/ -> bytes


def font_file():
    for p in FONT_PATHS:
        if os.path.exists(p):
            return p
    sys.exit("make-placeholder-assets: DejaVu Sans Mono is not installed (fonts-dejavu-core)")


def pil_font(size):
    return ImageFont.truetype(font_file(), size)


def add(path, data):
    if isinstance(data, str):
        data = data.encode("utf-8")
    files[path] = data


def png(img):
    b = io.BytesIO()
    img.save(b, "PNG", optimize=False)
    return b.getvalue()


COLOURS = [(200, 60, 60), (60, 160, 60), (60, 90, 200), (200, 160, 40), (150, 60, 180), (40, 170, 170)]


def box(w, h, label, colour=(90, 90, 120), border=(255, 255, 255)):
    img = Image.new("RGBA", (w, h), colour + (255,))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w - 1, h - 1], outline=border + (255,), width=max(1, min(w, h) // 40))
    size = max(8, min(32, h // 4))
    d.text((6, 6), label, fill=(255, 255, 255, 255), font=pil_font(size))
    return img


def image(path, w, h, label=None, colour=(90, 90, 120)):
    add("images/" + path + ".png", png(box(w, h, label or path, colour)))


def atlas(path, anims, w=200, h=200):
    """A Sparrow atlas (path.png and path.xml) with the given animations,
    each a list of frames: anims = {"prefix": count}."""
    frames = []
    for i, (prefix, count) in enumerate(anims.items()):
        for f in range(count):
            frames.append((prefix + "%04d" % f, COLOURS[i % len(COLOURS)], "%s %d" % (prefix, f)))
    cols = max(1, min(len(frames), 8))
    rows = (len(frames) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * w, rows * h), (0, 0, 0, 0))
    xml = ['<?xml version="1.0" encoding="utf-8"?>',
           '<TextureAtlas imagePath="%s.png">' % os.path.basename(path)]
    for n, (name, colour, label) in enumerate(frames):
        x, y = (n % cols) * w, (n // cols) * h
        # a box that moves a little from frame to frame, so a picture shows the animation
        shift = (n * 7) % 20
        sheet.paste(box(w - 20, h - 20, label, colour), (x + shift // 2, y + 10))
        xml.append('\t<SubTexture name="%s" x="%d" y="%d" width="%d" height="%d"/>' % (name, x, y, w, h))
    xml.append("</TextureAtlas>")
    add("images/" + path + ".png", png(sheet))
    add("images/" + path + ".xml", "\n".join(xml) + "\n")


def alphabet(sheet, colour):
    """A Sparrow atlas of letters and digits, each drawn with the font: the
    frames are "letter-<char>0000"."""
    chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    w, h = 48, 64
    img = Image.new("RGBA", (w * len(chars), h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    f = pil_font(52)
    xml = ['<?xml version="1.0" encoding="utf-8"?>', '<TextureAtlas imagePath="%s.png">' % os.path.basename(sheet)]
    for i, c in enumerate(chars):
        d.text((i * w + 6, 2), c, fill=colour + (255,), font=f, stroke_width=2, stroke_fill=(0, 0, 0, 255))
        xml.append('\t<SubTexture name="letter-%s0000" x="%d" y="0" width="%d" height="%d"/>' % (c, i * w, w, h))
    xml.append("</TextureAtlas>")
    add("images/" + sheet + ".png", png(img))
    add("images/" + sheet + ".xml", "\n".join(xml) + "\n")


def tone(path, seconds, freq, beep_every=None):
    """An Ogg Vorbis file: a sine tone, or short beeps every beep_every seconds."""
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "t.ogg")
        if beep_every:
            src = "sine=frequency=%d:sample_rate=44100:duration=%f" % (freq, seconds)
            flt = "volume='if(lt(mod(t,%f),0.08),0.6,0)':eval=frame" % beep_every
            args = ["-f", "lavfi", "-i", src, "-af", flt]
        else:
            args = ["-f", "lavfi", "-i", "sine=frequency=%d:sample_rate=44100:duration=%f" % (freq, seconds), "-af", "volume=0.3"]
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y"] + args +
                       ["-ac", "2", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "2",
                        "-fflags", "+bitexact", "-flags:a", "+bitexact", "-map_metadata", "-1", out],
                       check=True)
        with open(out, "rb") as f:
            add(path, f.read())


def make():
    # ---- fonts
    with open(font_file(), "rb") as f:
        mono = f.read()
    for name in ("vcr.ttf", "StatusPlz.ttf", "MPLUS1Code-Regular.ttf", "pixel.otf"):
        add("fonts/" + name, mono)

    # ---- the menus' lettering (Alphabet)
    for name, colour in (("bold", (255, 255, 255)), ("normal", (20, 20, 20))):
        alphabet("menus/alphabet-" + name, colour)
        add("data/alphabet/%s.xml" % name, """<!DOCTYPE codename-engine-alphabet-font>
<alphabetFont fps="12" advance="48" lineGap="70" forceCasing="upper">
	<spritesheet>menus/alphabet-%s</spritesheet>
	<defaultAnim>letter-LETTER</defaultAnim>
</alphabetFont>
""" % name)

    # ---- the title screen
    add("data/titlescreen/titlescreen.xml", """<!DOCTYPE codename-titlestate >
<titlestate>
	<sprites folder="menus/titlescreen">
		<sprite name="logo" sprite="logo" x="-150" y="-100" beatInterval="1"/>
	</sprites>
	<intro length="4">
		<text beat="1">
			<line text="placeholder" />
		</text>
		<text beat="2" />
		<text beat="3">
			<line text="chimera" />
		</text>
	</intro>
</titlestate>
""")
    add("data/titlescreen/introText.txt", "placeholder--assets\nchimera--core\n")
    atlas("menus/titlescreen/logo", {"logo bumpin": 4}, 600, 400)
    atlas("menus/titlescreen/titleEnter", {"Press Enter to Begin": 4, "ENTER PRESSED": 4}, 800, 100)
    image("menus/titlescreen/newgrounds_logo", 300, 300)

    # ---- music
    tone("music/freakyMenu.ogg", 8.0, 440, beep_every=60.0 / 102)
    add("music/freakyMenu.ini", "BPM = 102\n")

    play()


def character(name, colour, player=False):
    """A character: its data file and its atlas, with an idle dance and the
    four singing poses (and missing ones for the player)."""
    anims = {"idle": 4, "up": 2, "down": 2, "left": 2, "right": 2}
    if player:
        anims.update({"up miss": 2, "down miss": 2, "left miss": 2, "right miss": 2})
    atlas("characters/" + name, {"%s %s" % (name, a): n for a, n in anims.items()}, 300, 400)
    lines = ['<!DOCTYPE codename-engine-character>',
             '<character y="%d" sprite="%s"%s icon="%s" color="#%02X%02X%02X">' % (
                 350 if player else 100, name, ' isPlayer="true"' if player else "", name, *colour)]
    lines.append('\t<anim name="idle" anim="%s idle" fps="24" loop="false"/>' % name)
    for d in ("UP", "DOWN", "LEFT", "RIGHT"):
        lines.append('\t<anim name="sing%s" anim="%s %s" fps="24" loop="false"/>' % (d, name, d.lower()))
        if player:
            lines.append('\t<anim name="sing%smiss" anim="%s %s miss" fps="24" loop="false"/>' % (d, name, d.lower()))
    lines.append("</character>")
    add("data/characters/%s.xml" % name, "\n".join(lines) + "\n")
    # the health bar's icon: normal and losing, side by side
    img = Image.new("RGBA", (300, 150), (0, 0, 0, 0))
    img.paste(box(140, 140, name, colour), (5, 5))
    img.paste(box(140, 140, name + " :(", tuple(c // 2 for c in colour)), (155, 5))
    add("images/icons/%s.png" % name, png(img))


def song(name, bpm, beats):
    """A song: its meta, a chart for "normal" with the player's notes on the
    beats and the opponent's between them, an instrumental of beeps on the
    beats and a voice track of a quiet tone."""
    beat_ms = 60000.0 / bpm
    seconds = beats * beat_ms / 1000.0 + 2.0
    add("songs/%s/meta.json" % name, json.dumps({
        "displayName": name, "bpm": bpm, "icon": "dad", "color": "#9271FD",
        "difficulties": ["normal"], "needsVoices": True, "stepsPerBeat": 4, "beatsPerMeasure": 4,
        "coopAllowed": False, "opponentModeAllowed": False}, indent="\t"))
    player, opponent = [], []
    for b in range(4, beats):
        t = round(b * beat_ms)
        if b % 2 == 0:
            player.append({"id": b % 4, "sLen": 0, "time": t, "type": 0})
        else:
            opponent.append({"id": (b * 3) % 4, "sLen": 0, "time": t, "type": 0})
    chart = {
        "codenameChart": True, "scrollSpeed": 1, "noteTypes": [], "stage": "stage",
        "events": [{"params": [1], "name": "Camera Movement", "time": 0}],
        "strumLines": [
            {"position": "dad", "visible": True, "type": 0, "characters": ["dad"], "notes": opponent},
            {"position": "boyfriend", "visible": True, "type": 1, "characters": ["bf"], "notes": player},
            {"position": "girlfriend", "visible": False, "type": 2, "characters": ["gf"], "notes": []},
        ],
    }
    add("songs/%s/charts/normal.json" % name, json.dumps(chart))
    tone("songs/%s/song/Inst.ogg" % name, seconds, 660, beep_every=beat_ms / 1000.0)
    tone("songs/%s/song/Voices.ogg" % name, seconds, 220)


def play():
    """What a song needs: the stage, the characters, the notes and their
    splashes, the countdown, the ratings and the sounds."""
    add("data/stages/stage.xml", """<!DOCTYPE codename-engine-stage>
<stage zoom="0.9" name="stage" folder="stages/default/" startCamPosY="600" startCamPosX="1000">
	<sprite name="bg" x="-600" y="-200" sprite="back" scroll="0.9" />
	<girlfriend />
	<dad />
	<boyfriend />
</stage>
""")
    image("stages/default/back", 2400, 1400, "stage", (40, 40, 70))
    character("bf", (49, 176, 209), player=True)
    character("dad", (175, 102, 206))
    character("gf", (165, 0, 77))
    img = Image.new("RGBA", (300, 150), (0, 0, 0, 0))
    img.paste(box(140, 140, "face"), (5, 5))
    img.paste(box(140, 140, "face :("), (155, 5))
    add("images/icons/face.png", png(img))
    notes = {}
    for d, c in (("left", "purple"), ("down", "blue"), ("up", "green"), ("right", "red")):
        notes["arrow" + d.upper()] = 1
        notes[c] = 1
        notes[d + " press"] = 3
        notes[d + " confirm"] = 3
        notes[c + " hold piece"] = 1
        notes[c + " hold end"] = 1
    notes["pruple end hold"] = 1   # the name the engine looks for
    atlas("game/notes/default", notes, 160, 160)
    splashes = {}
    lines = ['<!DOCTYPE codename-engine-splashes>', '<splashes sprite="game/splashes/default" alpha="0.6">']
    for i, (d, c) in enumerate((("left", "purple"), ("down", "blue"), ("up", "green"), ("right", "red"))):
        splashes["note impact 1 " + c] = 3
        splashes["note impact 2 " + c] = 3
        lines.append('\t<strum id="%d">' % i)
        lines.append('\t\t<anim name="splash%s1" anim="note impact 1 %s" fps="24" x="0" y="0" />' % (d, c))
        lines.append('\t\t<anim name="splash%s2" anim="note impact 2 %s" fps="24" x="0" y="0" />' % (d, c))
        lines.append("\t</strum>")
    lines.append("</splashes>")
    atlas("game/splashes/default", splashes, 200, 200)
    add("data/splashes/default.xml", "\n".join(lines) + "\n")
    for n in ("ready", "set", "go"):
        image("game/" + n, 500, 200, n.upper())
    image("game/healthBar", 600, 20, "", (30, 30, 30))
    for n in ("sick", "good", "bad", "shit", "combo"):
        image("game/score/" + n, 300, 120, n)
    for n in range(10):
        image("game/score/num%d" % n, 60, 80, str(n))
    for i, n in enumerate(("intro3", "intro2", "intro1", "introGo")):
        tone("sounds/%s.ogg" % n, 0.3, 440 + 110 * i)
    for i in (1, 2, 3):
        tone("sounds/missnote%d.ogg" % i, 0.2, 150)
    song("test", 120, 40)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    make()
    with zipfile.ZipFile(sys.argv[1], "w", zipfile.ZIP_DEFLATED) as z:
        for path in sorted(files):
            info = zipfile.ZipInfo("assets/" + path, date_time=(2000, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            z.writestr(info, files[path])
    print("make-placeholder-assets: %d files in %s" % (len(files), sys.argv[1]))


if __name__ == "__main__":
    main()
