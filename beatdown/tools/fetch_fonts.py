#!/usr/bin/env python3
"""Download the static font files BEATDOWN bundles (run once; outputs are committed).

Reads file hashes from the google_fonts package in the pub cache so the files are
byte-identical to what the package would fetch at runtime, and names them the way
google_fonts expects for asset lookup (Family-Variant.ttf).

Usage: python3 tools/fetch_fonts.py [path-to-google_fonts-package]
"""
import glob, os, re, sys, urllib.request

WANT = {
    "rubikSprayPaint": ["Regular"], "blackOpsOne": ["Regular"], "permanentMarker": ["Regular"],
    "spaceGrotesk": ["Regular", "Medium", "Bold"],
    "playfairDisplay": ["Italic", "BoldItalic"], "cormorantGaramond": ["Bold"],
    "inter": ["Regular", "Medium", "Bold"],
    "metalMania": ["Regular"], "oswald": ["SemiBold"],
    "orbitron": ["ExtraBold"], "audiowide": ["Regular"], "exo2": ["Regular", "Medium", "Bold"],
}
W = {"w100": "Thin", "w200": "ExtraLight", "w300": "Light", "w400": "Regular", "w500": "Medium",
     "w600": "SemiBold", "w700": "Bold", "w800": "ExtraBold", "w900": "Black"}

def variant(weight, style):
    n = W[weight]
    if style == "italic":
        return "Italic" if n == "Regular" else n + "Italic"
    return n

def main():
    pkg = sys.argv[1] if len(sys.argv) > 1 else sorted(glob.glob(
        os.path.expanduser("~/.pub-cache/hosted/pub.dev/google_fonts-*")))[-1]
    src = "".join(open(f).read() for f in glob.glob(pkg + "/lib/src/google_fonts_parts/*.dart"))
    out = os.path.join(os.path.dirname(__file__), "..", "assets", "google_fonts")
    for method, variants in WANT.items():
        m = re.search(r"static TextStyle %s\(\{.*?\n  \}\n" % method, src, re.S)
        body = m.group(0)
        family = re.search(r"fontFamily: '([^']+)'", body).group(1).replace(" ", "")
        found = {}
        for w, s, h in re.findall(
                r"FontWeight\.(w\d00),\s*fontStyle: FontStyle\.(\w+),\s*\):\s*(?:const )?GoogleFontsFile\(\s*'([0-9a-f]+)'", body):
            found[variant(w, s)] = h
        for v in variants:
            dest = os.path.join(out, "%s-%s.ttf" % (family, v))
            urllib.request.urlretrieve("https://fonts.gstatic.com/s/a/%s.ttf" % found[v], dest)
            print(os.path.basename(dest), os.path.getsize(dest))

def roboto_condensed():
    """Roboto Condensed is not in the google_fonts package's catalogue, so it is fetched
    from the Google Fonts CSS API and declared under `fonts:` in pubspec.yaml instead."""
    out = os.path.join(os.path.dirname(__file__), "..", "assets", "google_fonts")
    req = urllib.request.Request(
        "https://fonts.googleapis.com/css2?family=Roboto+Condensed:wght@400;500;700", headers={"User-Agent": "curl/8"})
    css = urllib.request.urlopen(req).read().decode()
    for w, url in re.findall(r"font-weight: (\d+);.*?url\((https://[^)]+\.ttf)\)", css, re.S):
        dest = os.path.join(out, "RobotoCondensed-%s.ttf" % W["w" + w])
        urllib.request.urlretrieve(url, dest)
        print(os.path.basename(dest), os.path.getsize(dest))

if __name__ == "__main__":
    main()
    roboto_condensed()
