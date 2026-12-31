# NVIDIA SimReady Assets in Aphelion

NVIDIA's [SimReady dataset](https://huggingface.co/datasets/nvidia/simready-assets) contains 3,285 OpenUSD props under CC BY 4.0. The pinned revision is `c87614185fef57102b9c9dc1d44b5fa7a2a5d844` (3,285 directories). It is primarily everyday, industrial, medical and household objects; it is not an astronomy catalog. No planet, spacecraft or telescope models were identified by directory name. These are for illustrative decor, not scientific evidence.

## Select and convert models

From the Aphelion checkout:

```sh
python3 tools/simready.py search candle
python3 tools/simready.py fetch decor_candle_a01
python3 -m venv .simready-cache/venv
.simready-cache/venv/bin/pip install usd-core==26.11
.simready-cache/venv/bin/python tools/simready_usdz.py \
  .simready-cache/c87614185fef57102b9c9dc1d44b5fa7a2a5d844/decor_candle_a01 \
  native-ios/Resources/Holiday/simready-candle.usdz
```

Search queries fetch names only. Fetch requires a single asset and enforces a default 64 MiB package cap; all USD dependencies and attribution stay together. Package file size, LFS and BOM SHA-256 hashes are verified. The source cache is ignored by Git; it is not bundled in the app. For a different dataset revision use `--revision SHA` before the subcommand. Run the converter on verified local packages only; the default USDZ budget is 8 MiB. For complex assets, review geometry, textures, material compatibility and visual scale before shipping.

The initial candle is included in the fireplace/classic Holiday scenes through SceneKit, with its original CC BY 4.0 credit and conversion notes in the app source credits. It does not need network access, NVIDIA libraries or a new iOS dependency. If loading fails, the Holiday scene continues without the candles. Scientific body rendering and AR are unchanged.
