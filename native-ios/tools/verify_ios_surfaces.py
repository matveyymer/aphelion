"""Verify the Xcode product ships with the system integration, not just source files."""
from pathlib import Path
import plistlib
import subprocess
import sys

app = Path(sys.argv[1])
def read_plist(bundle):
    with (bundle / "Info.plist").open("rb") as file:
        return plistlib.load(file)

def check(condition, message):
    if not condition:
        sys.exit(message)

info = read_plist(app)
expected = info["CFBundleIdentifier"] + ".widgets"
check(info.get("NSSupportsLiveActivities") is True, "Host must support Live Activities")
schemes = {scheme for item in info.get("CFBundleURLTypes", [])
           for scheme in item.get("CFBundleURLSchemes", [])}
check("aphelion-native" in schemes, "Host is missing the widget URL scheme")
extensions = list((app / "PlugIns").glob("*.appex"))
check(len(extensions) == 1, "Expected exactly one embedded widget extension")
extension = extensions[0]
widget = read_plist(extension)
check(widget.get("CFBundleIdentifier") == expected, "Invalid widget bundle identifier")
check(widget.get("NSExtension", {}).get("NSExtensionPointIdentifier") == "com.apple.widgetkit-extension",
      "Expected WidgetKit extension point")
for key in ("CFBundleShortVersionString", "CFBundleVersion"):
    check(bool(info.get(key)) and widget.get(key) == info.get(key), f"App and extension {key} must match")
check((extension / widget["CFBundleExecutable"]).stat().st_size > 0, "Widget executable is missing")
for language in ("en", "ru"):
    check((extension / f"{language}.lproj" / "Localizable.strings").is_file(),
          f"Widget missing {language} localization")
for name in ("mercury", "venus", "earth", "mars", "jupiter", "saturn", "uranus", "neptune"):
    path = extension / f"{name}.jpg"
    check(path.is_file() and path.stat().st_size > 0, f"Widget missing {name} texture")
check((extension / "de.json").read_bytes() == (app / "de.json").read_bytes(),
      "Widget and app must include the same DE440 samples")
print(f"Verified eight planet textures and DE440 in the widget extension")
print(f"Verified widgets, Live Activities and URL scheme: {extension.name}")

# The exoplanet card must ship the real labels in each supported language.
card_keys = (
    "card.exoplanet",
    "card.exoplanet.type",
    "card.exoplanet.visual",
    "card.exoplanet.temperature",
    "card.exoplanet.noData",
    "card.exoplanet.type.rocky",
    "card.exoplanet.type.subNeptune",
    "card.exoplanet.type.neptune",
    "card.exoplanet.type.gasGiant",
    "card.exoplanet.type.unknown",
    "card.exoplanet.visual.rocky",
    "card.exoplanet.visual.subNeptune",
    "card.exoplanet.visual.neptune",
    "card.exoplanet.visual.gasGiant",
)
for language in ("en", "ru"):
    path = app / f"{language}.lproj" / "Localizable.strings"
    check(path.is_file(), f"App missing {language} localization")
    data = subprocess.check_output(["/usr/bin/plutil", "-convert", "xml1", "-o", "-", str(path)])
    strings = plistlib.loads(data)
    for key in card_keys:
        value = strings.get(key)
        check(isinstance(value, str) and bool(value.strip()) and value != key,
              f"Missing localized exoplanet label {language}: {key}")
print("Verified exoplanet card labels in Russian and English")
