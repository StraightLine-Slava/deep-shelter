"""Build the original five-point reward glyph. Requires fontTools for regeneration only."""
from math import cos, sin, tau
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

font = FontBuilder(1000, isTTF=True)
font.font.recalcTimestamp = False
font.font["head"].created = font.font["head"].modified = 3800000000
font.setupGlyphOrder([".notdef", "star"])
font.setupCharacterMap({0x2605: "star"})
pen = TTGlyphPen(None)
for i in range(10):
    angle = i * tau / 10
    radius = 465 if i % 2 == 0 else 204
    point = (round(500 + radius * sin(angle)), round(350 + radius * cos(angle)))
    (pen.moveTo if i == 0 else pen.lineTo)(point)
pen.closePath()
font.setupGlyf({".notdef": TTGlyphPen(None).glyph(), "star": pen.glyph()})
font.setupHorizontalMetrics({".notdef": (600, 0), "star": (1000, 58)})
font.setupHorizontalHeader(ascent=900, descent=-200)
font.setupNameTable({"familyName": "Shelter Symbols", "styleName": "Regular"})
font.setupOS2(sTypoAscender=900, sTypoDescender=-200, usWinAscent=900, usWinDescent=200)
font.setupPost()
font.save(Path(__file__).resolve().parents[1] / "assets/ui/fonts/ShelterSymbols.ttf")
