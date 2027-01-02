# Publishing RetroWeather

These instructions cover the public Open-Meteo edition. The build command runs locally and never uploads a file. For wireless testing on your own watches, follow the [private beta steps](../README.md#private-beta-testing). Keep the beta and public listings separate.

## Before submitting

- Test the live widget on a watch with Garmin Connect. Check a fresh GPS fix, a fixed location, a manual refresh, switching units and opening the saved forecast while the phone is disconnected. Check the glance on the 965 and compare the screen images below with the installed version.
- Review [Garmin’s app guidelines](https://developer.garmin.com/connect-iq/articles/app-review-guidelines/Overview.html). Use original branding and make the location use, phone requirement and limitations clear. Check the permission flow on a fresh installation and obtain any required consent.
- Review and personalize the [privacy notice draft](PRIVACY.md). Verify the publisher identity, working contact route and applicable privacy requirements. Make the notice publicly available and include its link in the listing. A local file path will not work for users.
- Check [Open-Meteo’s terms](https://open-meteo.com/en/terms) and [usage limits](https://open-meteo.com/en/pricing). This build is intended for a noncommercial, ad-free widget with no subscription. The free service limits requests by application and IP address. Its 10,000 daily calls are not a guaranteed allowance per watch. Some requests count as more than one call. Reassess capacity if the audience grows. Arrange commercial access before monetizing.
- Keep a private backup of the [developer signing key](https://developer.garmin.com/connect-iq/connect-iq-basics/getting-started/). The default file here is `.local/developer_key.der`. If you set `CIQ_DEVELOPER_KEY`, back up that file instead. Keep the same key and application ID for updates. Never upload the key.

## Export and submit

1. Install the Connect IQ profiles for the seven models in `manifest.xml`. Run `python3 scripts/build.py --store` from the project root. The result is one signed `build/store/RetroWeather.iq` containing the supported hardware variants. The store build defaults to GPS, live Open-Meteo, mmHg for pressure and the watch’s units for other readings. It excludes private provider settings, relay tokens and fixed locations.
2. Open the public listing in the [Connect IQ Developer Dashboard](https://apps-developer.garmin.com/en-US/developer/dashboard) and choose **Upload New Version**. For a first submission, use [Upload an App](https://apps-developer.garmin.com/en-US/developer/upload) and complete any developer profile and agreement prompts. Upload `RetroWeather.iq`. The separate `WEATHER.PRG` files are for direct installation on individual watches.
3. After validation, complete the listing with the app name, version, description, support details, privacy notice link, screenshots and any other requested details. Use the free option for this noncommercial edition. Describe both permissions. **Positioning** supplies local coordinates. **Communications** requests forecasts through the phone and opens provider links.
4. Submit for review. [Garmin’s submission guide](https://developer.garmin.com/connect-iq/submit-an-app/) explains how the developer can preview and download the app while it is pending. Public availability follows approval. For updates, export a fresh package and update the existing listing.

## RetroWeather listing files

Both builds appear as **RetroWeather** on the watch. Use `build/beta/RetroWeatherBeta.iq` for updates to the private beta listing and `build/store/RetroWeather.iq` for the public listing. The two packages have separate application IDs. Only the 935 and 965 private builds include **MENU → Beta 1.3 timings**. The [beta release notes](../listing/english/beta-whats-new.txt) describe that menu.

| Connect IQ field | File |
| --- | --- |
| Cover image | [500 × 500 PNG](../listing/cover-500.png) |
| Screen images | Choose from the [965 previews](../listing/screens) or [935 previews](../listing/screens-935). The sixth image shows pressure. |
| Optional device icons | [64 colors](../listing/icons/icon-64colors.png) and [24-bit RGB](../listing/icons/icon-24bit.png), both 128 × 128 |
| English text | [Title](../listing/english/title.txt), [description](../listing/english/description.txt) and [what’s new](../listing/english/whats-new.txt) |
| Optional hero | [1440 × 720 PNG](../listing/hero-1440x720.png) |

Upload the PNG files individually. The numbered previews show the widget’s demo data rendered from simulator drawing commands. See the [artwork notes](STORE-ARTWORK.md) for the generation prompts and rendering details.

## Reviewer notes

In the widget settings, enable **Preview with sample data** to inspect all six pages without location access or a network connection. Press DOWN or swipe up from Air Quality to view pressure, visibility and cloud cover. Under **Menu → Pressure units**, the sample reading should show 762 mmHg, 1016 hPa or 30.01 inHg depending on the selection. Disable preview to switch back to live data. For a reproducible fixed location, enter `40.71,-74.01` in the latitude and longitude field and `New York` as the optional label. Clearing the coordinate field restores automatic location. The app requires no account or weather API key.
