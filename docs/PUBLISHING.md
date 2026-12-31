# Publishing Weather Now

These instructions cover the public Open-Meteo edition. The build command runs locally and never uploads a file. For wireless testing on your own watches, follow the [private beta steps](../README.md#private-beta-testing). Keep the beta and public listings separate.

## Before submitting

- Test the live widget on a watch with Garmin Connect. Check a fresh GPS fix, a fixed location, a manual refresh, switching units and opening the saved forecast while the phone is disconnected. Check the glance on the 965. Capture actual screenshots of the pages for the store. The README previews are illustrations.
- Review [Garmin’s app guidelines](https://developer.garmin.com/connect-iq/articles/app-review-guidelines/Overview.html). Use original branding and make the location use, phone requirement and limitations clear. Check the permission flow on a fresh installation and obtain any required consent.
- Review and personalize the [privacy notice draft](PRIVACY.md). Verify the publisher identity, working contact route and applicable privacy requirements. Make the notice publicly available and include its link in the listing. A local file path will not work for users.
- Check [Open-Meteo’s terms](https://open-meteo.com/en/terms) and [usage limits](https://open-meteo.com/en/pricing). This build is intended for a noncommercial, ad-free widget with no subscription. The free service limits requests by application and IP address. Its 10,000 daily calls are not a guaranteed allowance per watch. Some requests count as more than one call. Reassess capacity if the audience grows. Arrange commercial access before monetizing.
- Keep a private backup of the [developer signing key](https://developer.garmin.com/connect-iq/connect-iq-basics/getting-started/). The default file here is `.local/developer_key.der`. If you set `CIQ_DEVELOPER_KEY`, back up that file instead. Keep the same key and application ID for updates. Never upload the key.

## Export and submit

1. Install the Connect IQ profiles for the seven models in `manifest.xml`. Run `python3 scripts/build.py --store` from the project root. The result is one signed `build/store/WeatherNow.iq` containing the supported hardware variants. The store build defaults to GPS, live Open-Meteo and the watch’s units. It excludes private provider settings, relay tokens and fixed locations.
2. Sign in with your Garmin account at [Submit an App](https://apps.garmin.com/en-US/developer/upload) and complete any developer profile and agreement prompts. Upload `WeatherNow.iq`. The separate `WEATHER.PRG` files are for direct installation on individual watches.
3. After validation, complete the listing with the app name, version, description, support details, privacy notice link, screenshots and any other requested details. Use the free option for this noncommercial edition. Describe both permissions. **Positioning** supplies local coordinates. **Communications** requests forecasts through the phone and opens provider links.
4. Submit for review. [Garmin’s submission guide](https://developer.garmin.com/connect-iq/submit-an-app/) explains how the developer can preview and download the app while it is pending. Public availability follows approval. For updates, export a fresh package and update the existing listing.

## Suggested listing text

### Weather Now

Check the next 12 hours and the next four days from your wrist. See the current and feels-like temperatures, wind, precipitation chances and daily highs and lows. The trend chart combines temperature and precipitation. The conditions page shows humidity, dew point, UV index and U.S. air quality when available.

Open the widget for a forecast. On older watches press START to enter the pages, then use UP and DOWN. On Hourly, press START or tap to see the next four hours. Use the menu to refresh, get a new GPS fix or switch between Celsius and Fahrenheit.

Live weather requires an internet-connected phone running Garmin Connect. Weather Now sends coordinates rounded to two decimals to Open-Meteo. Set a fixed location in the app settings to skip GPS. Saved readings are available offline for up to 24 hours. Forecasts update when you open or refresh the widget. The 965 glance shows the last saved reading.

[Weather data by Open-Meteo](https://open-meteo.com/). Air quality from [CAMS ENSEMBLE](https://confluence.ecmwf.int/spaces/CKB/pages/202173092/CAMS+Regional+European+air+quality+analysis+and+forecast+data+documentation) via Open-Meteo. Data under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), formatted for the watch with rounded values, unit conversions, local times and condition icons.

## Reviewer notes

In the widget settings, enable **Preview with sample data** to inspect all five pages without location access or a network connection. Disable preview to switch back to live data. For a reproducible fixed location, enter `40.71,-74.01` in the latitude and longitude field and `New York` as the optional label. Clearing the coordinate field restores automatic location. The app requires no account or weather API key.
