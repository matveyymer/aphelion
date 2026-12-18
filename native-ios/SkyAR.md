# Experimental AR sky

Open Space → ⋯ → Sky in AR. The former AURORA code remains a shortcut, not a requirement. AR requires a supported iPhone and camera/while-in-use location permission. The camera and location session starts only while entering and using this view; images and location are not recorded or uploaded by Aphelion. The ordinary simulator clock is independent.

Camera mode requires a confident on-device sky mask before showing position guides and names; stale or uncertain masks hide overlays. On LiDAR devices close, high-confidence depth also vetoes overlays. The model can mistake dim skies, glass, or sky-like surfaces, and does not verify that a specific star is visible. The separate By direction list shows calculated azimuth and altitude without the camera, even indoors.

Before XcodeGen, run `bash native-ios/tools/prepare_sky_model.sh` to fetch the pinned, checksum-verified Core ML model. CI checks the compiled model and MIT license are both in the app. The model runs offline; no frames leave the device.

ARKit tracking with gravity-and-heading alignment keeps the overlay relative to the actual horizon. Aphelion projects a real-time geometric ephemeris into the observer’s frame (lunar parallax, approximate precession and sidereal-time conversion). It does not identify lights from camera pixels and does not model cloud cover, atmospheric refraction, or high-precision apparent places. Device heading and night camera tracking can drift. Models are intentionally enlarged. The Sun is not targeted; never look directly at the Sun. The initial star list is deliberately limited to bright catalog stars, with stars shown after civil twilight.

On-device checks: deny camera, then grant it in iOS; test location denial and reduced accuracy; leave AR and background the app to check session shutdown. At night compare the Moon/bright stars against a true-north reference, pan across the sky and verify overlays stay on their directions rather than at the center. Verify the overlay keeps its position after device tilt, and the original map, time, and graphics settings still work after exit. Check cameras in landscape only if the OS permits rotating this app.

The camera shows tappable names and small, open position guides, not 3D models. The guide leaves the corresponding camera pixels visible; a short leader joins the name when the space between them is also clear sky. Tap either to fly from the calculated position into the high-resolution interactive preview. The compass reflects azimuth where the phone is not pointed nearly straight up/down. To compensate for device heading bias, choose Align with the sky from a known object, then tap that actual light in the camera. Calibration is session-only, rejects large offsets, and does not detect stars automatically.

Test indoors against a wall, at a window with the frame visible, panning across a roof/tree boundary, and under dark/cloudy sky. Compare against By direction, verify the camera indicator turns off in that mode, and inspect the transparent close-up over the blurred camera.

AR settings provide display-only camera dimming, an optional muted red interface, and a stellar brightness cutoff based on [Hipparcos Johnson V](https://vizier.cfa.harvard.edu/cgi-bin/VizieR-3?-source=I%2F239). The Moon and planets are unaffected. The cutoff uses catalog reference brightness, not measured light in the camera or predicted variability. Changing the dimming or red interface does not change the sky mask or the capture exposure.

Open the upper-left menu for AR settings or to switch between Camera and By direction. The top-right X is the only AR exit; the calculated-position notice now sits with the compass rather than the bottom tab bar.
