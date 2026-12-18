"""Regrade existing OPAL ice giant atlas JPEGs against an approximate visible gamut.

Requires Pillow and numpy. Input: the ungraded 1024x512 Uranus/Neptune maps
(see TextureSources.md). Output: the same dimensions, orientation and spatial data.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image

# sRGB medians sampled within 35 px of each disc center in Fig. 7's top row:
# HST/STIS spectra reconstructed into sRGB, at matched display size/brightness.
# https://doi.org/10.1093/mnras/stad3761
PROFILES = {
    "uranus": ((203, 236, 251), 233),
    "neptune": ((189, 227, 249), 221),
}
Y = np.array((0.2126, 0.7152, 0.0722))


def decode(srgb):
    return np.where(srgb <= 0.04045, srgb / 12.92, ((srgb + 0.055) / 1.055) ** 2.4)


def encode(linear):
    return np.where(linear <= 0.0031308, linear * 12.92, 1.055 * linear ** (1 / 2.4) - 0.055)


def rebalance(img, reference, blue_level):
    src = decode(np.asarray(img.convert("RGB"), dtype=np.float64) / 255)
    light = src @ Y
    equator = np.median(light[len(light)*3//8:len(light)*5//8])
    target = decode(np.array(reference) / 255)
    target *= decode(blue_level / 255) / target[2]
    # Keep OPAL's band/cloud structure in the luminance channel. Narrow-band
    # RGB does not provide calibrated hues; pale highlights retain less chroma.
    # Neither the images nor these display levels are absolute photometry.
    relative_light = light / equator
    neutral = np.clip((relative_light - 1.03) * 1.3, 0, 0.58)[..., None]
    chroma = (1 - neutral) * target + neutral * (target @ Y)
    rgb = chroma * relative_light[..., None]
    peak = rgb.max(axis=-1, keepdims=True)
    rolloff = np.where(peak <= .90, peak, .90 + .10 * (-np.expm1(-(peak - .90)/.10)))
    rgb *= rolloff / np.maximum(peak, 1e-15)
    return Image.fromarray(np.uint8(np.clip(np.rint(encode(rgb) * 255), 0, 255)))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ungraded", type=Path, metavar="INPUT")
    parser.add_argument("balanced", type=Path, metavar="OUTPUT")
    args = parser.parse_args()
    if args.ungraded.resolve() == args.balanced.resolve():
        parser.error("use a different directory for output")
    args.balanced.mkdir(parents=True, exist_ok=True)
    for body, profile in PROFILES.items():
        with Image.open(args.ungraded / f"{body}.jpg") as im:
            out = rebalance(im, *profile)
        out.save(args.balanced / f"{body}.jpg", quality=96, subsampling=0, optimize=True)


if __name__ == "__main__":
    main()

