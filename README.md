# RetroWeather

A personal Garmin Connect IQ widget with six pages based on the [Forerunner 965 weather screens](https://support.garmin.com/en-US/?faq=Mxs4eRXzRdAYJ0h7yyWaj9). The standard build uses [Open-Meteo’s free tier](https://open-meteo.com/en/pricing) for noncommercial use. It needs no account, trial, API key or server of your own. Live updates use a paired phone with Garmin Connect and internet access.

![Forerunner 935 showing current weather, hourly and daily forecasts, a 12-hour chart, air quality and pressure](docs/fr935.png)

![The same six screens on a Forerunner 965](docs/fr965.png)

These previews use sample data, simulator drawing commands and Garmin font measurements. Colors and typography can vary on a physical watch. “Demo” marks sample readings. For live data, open **Menu → Data sources** to see the source and licence links. On touchscreens, the small information icon opens the weather source directly on the phone. The widget uses original weather icons and static skies. It does not include Garmin’s animated backgrounds or radar map.

## Choose the watch

Check the exact model in Garmin Express or on the watch. Garmin’s [Connect IQ device list](https://developer.garmin.com/connect-iq/compatible-devices/) has no Forerunner 635 target. Each model requires its own program. The widget needs Connect IQ 1.4.0 or later, which excludes some regional variants of the 235 and 630.

| Watch | Build target | Display |
| --- | --- | --- |
| Forerunner 935 | `fr935` | 240 × 240 |
| Forerunner 630 | `fr630` | 215 × 180 |
| Forerunner 235 | `fr235` | 215 × 180 |
| Forerunner 735XT | `fr735xt` | 215 × 180 |
| Forerunner 645 | `fr645` | 240 × 240 |
| Forerunner 645 Music | `fr645m` | 240 × 240 |
| Forerunner 965 | `fr965` | 454 × 454 with a glance |

## Build and install

For a wireless install, see [private beta testing](#private-beta-testing). If you already have the correct `WEATHER.PRG`, start at step 1 below. To build from source, install Python 3.9+, Java, the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) and the matching watch profile in SDK Manager. The build script needs only the Python standard library. If you created a virtual environment with `uv`, activate it with `source .venv/bin/activate` on your Mac. From the project root, run the command for your model.

```sh
python3 scripts/build.py fr935
```

This creates `build/fr935/WEATHER.PRG` with live Open-Meteo weather and automatic location. Substitute the target from the table for other watches. `--live` is an optional alias for the default.

1. Connect the watch by USB using a data cable. On a Mac, an MTP watch may need an MTP file transfer app.
2. [Copy the model-specific program](https://forums.garmin.com/developer/connect-iq/f/discussion/419051/sideloading-on-a-watch/2060657) to `GARMIN/APPS/WEATHER.PRG` on the watch. Eject it safely and disconnect. The direct-install builds share one application ID, so install only one of those at a time.
3. Open **RetroWeather** in the widget loop. On the 965, add the glance if needed, then open it to fetch the first forecast. Keep Garmin Connect online. Go outside for a GPS fix if prompted.

## Private beta testing

To install wirelessly on a 935 or 965, use [Garmin’s beta program](https://developer.garmin.com/connect-iq/core-topics/beta-apps/) and the Connect IQ Store phone app. Garmin’s direct installation of a local `.PRG` file uses USB.

1. Run `python3 scripts/build.py --beta` to generate `build/beta/RetroWeatherBeta.iq` for all supported watches. The command only creates a local file.
2. Sign in to the [Connect IQ Developer Dashboard](https://apps-developer.garmin.com/en-US/developer/dashboard) with the Garmin account paired to your watches. Open the **RetroWeather** listing marked **BETA** and choose **Upload New Version**. For a first upload, use [Upload an App](https://apps-developer.garmin.com/en-US/developer/upload) and check **Beta App**. Attach `RetroWeatherBeta.iq` and enter the new version.
3. On your phone, sign in to Garmin Connect and Connect IQ Store with the same account. Open the private listing link. If it opens the developer site on iPhone, [change the host to `apps.garmin.com`](https://forums.garmin.com/developer/connect-iq/f/connect-iq-web-store/427584/developer-dashboard-link/1996315?pifragment-1298=2), keep the same `/apps/…` path and tap the link in Notes or Mail.
4. In Connect IQ Store, select the watch, tap **Install** or **Update**, then sync with Garmin Connect over Bluetooth. Repeat with the other watch. Open the widget to get the first forecast.

Both builds appear as **RetroWeather**. On the 935 and 965, hold MENU in the widget and look for **Beta 1.3 timings** at the bottom of the list to identify the private build. The beta has its own app ID and settings. Update the same beta listing with future `--beta` builds. Use the [separate store export](#connect-iq-store) for public release.

## Location and units

By default, the widget uses a dated, recent watch position or a previously verified fix. An older saved location can remain visible for up to seven days and is labeled **Saved GPS** when appropriate. An undated or stale last-known position cannot silently replace the saved forecast location. **Update GPS** requests a fresh fix for up to 45 seconds, even if a weather request is already underway. The widget sends coordinates rounded to two decimal places through [Garmin Connect’s HTTPS bridge](https://developer.garmin.com/connect-iq/articles/core-topics/HTTPS.html) to Open-Meteo’s weather and air quality services.

To follow a specific place without using GPS, supply both coordinates. This example creates `build/fixed/fr935/WEATHER.PRG` for New York City.

```sh
python3 scripts/build.py fr935 --latitude 40.71 --longitude -74.01 --city 'New York' --units metric
```

`--city` is an optional display label. The coordinates select the forecast. The widget uses the forecast location’s UTC offset for hour and day labels and the watch’s 12/24-hour preference. `--units` accepts `auto` (watch temperature setting), `metric` (°C and km/h) or `imperial` (°F and mph). The menu lets you switch units on the watch.

Pressure defaults to **mmHg** (millimeters of mercury). Choose **Menu → Pressure units** on the watch or **Pressure units** in the widget’s Connect IQ settings to select **mmHg**, **hPa** or **inHg**. The choice is saved independently of temperature, wind and distance. For a sideloaded build, set the initial value with `--pressure-unit mmHg`, `--pressure-unit hPa` or `--pressure-unit inHg`.

Live simulator tests confirmed that Open-Meteo returned current conditions, hourly and daily forecasts, and air quality. Testing on physical watches is still pending.

## Controls

| Action | Result |
| --- | --- |
| START or tap on the main widget on older models | Open the interactive pages. UP/DOWN on the main widget scrolls the system widget loop. |
| UP/DOWN or vertical swipe in the interactive view | Cycle through six pages. From Air Quality, press DOWN or swipe up for Pressure. From Now, press UP to go straight to Pressure. |
| START or tap on Hourly | Cycle through four-hour groups. The white tick marks the selected group. |
| Hold MENU, or press START on another interactive page | Refresh, update GPS, switch units, preview sample data or open source and licence links on the phone. |
| BACK | Close the menu or return to the widget loop. |

## Reading the forecast

- **Now** shows the current and apparent temperatures. The central pair gives today’s high and low. The droplet shows the chance of precipitation for the first upcoming hour. The wind label gives the source direction and speed. The arrow points downwind.
- **Hourly** shows the next 12 forecast hours. Each precipitation percentage refers to the hour ending at the displayed time.
- **Daily** shows the four days after today. The percentage is the highest hourly chance of precipitation for that day.
- **Trend** uses an amber line for temperature and blue bars for precipitation probability from 0 to 100%.
- **Air Quality** shows dew point, UV index, humidity and the U.S. Air Quality Index when available. “Sensitive groups” abbreviates the AQI category for 101–150. The left gauge shows humidity and the right gauge shows UV. If air quality is unavailable, the page shows the weather description under **Conditions**.
- **Pressure** shows the forecast location’s mean sea-level pressure, visibility and cloud cover from the [current weather response](https://open-meteo.com/en/docs). Visibility uses kilometers in metric mode and miles in imperial mode. The page works independently of the air quality request. Dashes indicate unavailable readings. The watch’s own barometer is not used.

## Refresh and troubleshooting

Opening the widget first displays the saved forecast for the selected or last known location. After that first frame it checks the watch position and whether an update is due. If you have moved, the saved location can appear briefly while the watch checks its position. On a first installation the widget needs a location and a phone connection before it can display weather.

One request updates all three weather sections when the data reaches 20 minutes old, an hourly period elapses or the local day changes. Air quality is requested separately on refresh when the previous reading is at least an hour old. **Refresh** forces both requests. There is no background polling. The 965 glance only reads saved data.

A failed refresh retains valid weather sections for the same location for up to 24 hours. Elapsed hours are skipped. Air quality expires after two hours. The widget stores separate forecasts for each provider.

| Message | What to do |
| --- | --- |
| Check phone / Timed out | Check Bluetooth, Garmin Connect and internet access on the phone, then refresh. |
| No GPS fix | Move outdoors and choose **Update GPS**, or use a fixed location. |
| Check location | Check that latitude and longitude are valid decimal degrees in that order. |
| API limit | Wait for the provider’s quota to reset before refreshing. |
| Missing data | A response was incomplete. Reopen or refresh later. |

## Development

```sh
python3 scripts/build.py fr935 --test
python3 scripts/build.py fr965 --demo --simulate
python3 scripts/build.py fr935 --test --accuweather
node --test relay/server.test.mjs
```

The simulator needs a graphical session. The native tests use isolated app storage and controlled replies. They cover time zones, location changes, unit conversion, WMO codes, incomplete data, cache expiry, failed requests and navigation. `--demo` produces `build/demo/<target>/WEATHER.PRG` with offline sample data. A plain `monkey.jungle` build uses Open-Meteo.

The build script checks `CIQ_HOME`, `.local/garmin/sdk`, SDK Manager’s selection and `PATH`. It uses a PKCS#8 DER key at `CIQ_DEVELOPER_KEY` or generates `.local/developer_key.der` with OpenSSL. Keep your signing key private and backed up. When packaging all devices, SDK 9.3.1 reports the legacy property APIs on the 235 and 630 and skips variants that only support Connect IQ 1.3.1.

### Measuring startup and navigation

**Private beta 1.3 on the 935 and 965** includes a local timing menu. Load a forecast, close the widget and reopen it. On the 935, press START to enter details. Visit a few pages, then hold MENU and select **Beta 1.3 timings**. The readings cover this session and are never sent anywhere. The public build and regular USB builds omit the timing code.

For an offline benchmark on either profile, run the matching command.

```sh
python3 scripts/build.py fr935 --benchmark
python3 scripts/build.py fr965 --benchmark
```

Each command runs the simulator and builds `build/benchmark/<target>/WXBENCH.PRG`. To repeat the same test on hardware, copy that file to `GARMIN/APPS` on the matching watch. Open **RetroWeather Bench** and leave the buttons alone until the results appear. You can photograph the results in one shot. Reopen Bench to run it again.

Each run seeds a separate cache with an overcast reading, five days and twelve hours. The clock starts after seeding. The benchmark opens the widget, enters details with START on the 935, turns forward six times at 250 ms intervals and reverses six times at 75 ms intervals. Bench skips the 965 glance, so SDK 9.3.1 warns about a missing `getGlanceView` for this test build.

The report shows time to the cached forecast, time spent drawing it, how many of the twelve turns took less than 10 ms, the slowest turn and the largest timer delay. The separate START action on the 935 is excluded from the twelve turns. The simulator also prints the individual timings.

**RetroWeather Lab** is optional. It has its own app ID, settings and cache. It measures the same foreground events and also shows the initial glance time on the 965.

For wireless testing on both watches, run the following command.

```sh
python3 scripts/build.py --beta --timing
```

Upload `build/timing/beta/RetroWeatherLab.iq` as a **separate Beta App** named **RetroWeather Lab**. Follow the [private beta instructions](#private-beta-testing) for each watch. This optional package includes both the 935 and 965. Leave the existing RetroWeather listings unchanged.

For a USB install, use the command for your watch and copy `build/timing/<target>/WXTIME.PRG` to `GARMIN/APPS`.

```sh
python3 scripts/build.py fr935 --timing
python3 scripts/build.py fr965 --timing
```

Let Lab load real weather once, close it, then reopen it. On the 935 press START to enter the detail pages. Scroll in both directions, try the other hourly groups and hold MENU to see the timings in milliseconds.

On the 965, look at the Lab glance before opening it. The small number at the bottom measures the time from initialization to drawing the first glance, before drawing the timing label itself. Check that the glance shows weather when comparing saved launches. The full widget has a separate clock.

| Reading | What it measures |
| --- | --- |
| Saved, Empty or Demo open | From app initialization to the end of the first draw callback. Empty means no weather was available on that frame. |
| First draw | Time in the first draw callback, including any scheduling of deferred work. |
| Weather | From initialization to the first frame with a reading. On an empty cache this includes the wait for GPS and the phone. |
| Last turn, Worst turn, Turns | Input handler to completed draw for the latest and slowest navigation, and the number of completed changes this session. |
| Last draw, Worst draw | Time spent inside the draw callback on the latest turn and the most expensive redraw. The worst draw and worst turn can be different events. |
| Merged | Extra inputs received before a pending draw finished. The timer measures from the earliest of those inputs and counts the shared draw once. This row appears only if inputs overlapped. |

The [Connect IQ timer](https://developer.garmin.com/connect-iq/api-docs/Toybox/System.html#getTimer-instance_function) has millisecond resolution. A zero means both samples fell in the same tick. The readings exclude firmware launch time before the app runs, input queuing and display presentation after the callback. For end-to-end timing, record the button and display together with a high-speed camera. Compare cached and empty starts separately.

Both watches use Garmin system fonts and draw every page to the visible display. The 965 can prepare the next forecast while navigation pauses, then copy verified cached pixels to the display; if the cache is stale or reclaimed, it renders directly. The 935 keeps only one strip of the sunny background in memory at a time. See the [simulator comparison](docs/PERFORMANCE.md) for timings and limitations.

## Connect IQ Store

Run `python3 scripts/build.py --store` to create a signed `build/store/RetroWeather.iq` for all compatible variants of the seven watch models. This command only exports a local file. See the [publishing checklist and sample listing](docs/PUBLISHING.md) and [privacy notice draft](docs/PRIVACY.md) before submitting it to Garmin.

## Optional AccuWeather build

`python3 scripts/build.py fr935 --accuweather` selects [AccuWeather Core Weather](https://developer.accuweather.com/core-weather) and writes `build/private/fr935/WEATHER.PRG`. It requires your own active API access. Set `ACCUWEATHER_API_KEY`, place the key alone in `.local/accuweather.key` or use the hidden prompt. The program contains your key. Keep it private. The Open-Meteo build excludes the AccuWeather client and key settings.

Use `--location-key 349727 --city 'New York'` with `--accuweather` for a fixed AccuWeather location. This variant uses the watch’s time zone. On memory-constrained watches it requests compact forecasts, displaying a night icon or precipitation bar when detailed fields are missing. The [optional AccuWeather relay](relay/README.md) can reduce response sizes and keep the provider key on your server.

## Data credits

[Weather data by Open-Meteo](https://open-meteo.com/) from the [Forecast API](https://open-meteo.com/en/docs). Air quality uses [CAMS ENSEMBLE](https://confluence.ecmwf.int/spaces/CKB/pages/202173092/CAMS+Regional+European+air+quality+analysis+and+forecast+data+documentation) via the [Open-Meteo Air Quality API](https://open-meteo.com/en/docs/air-quality-api). The data are [licensed](https://open-meteo.com/en/licence) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The widget selects and rounds values, converts units, formats local times and maps condition codes to icons and captions.

This is an independent widget. The [AccuWeather logo](https://developer.accuweather.com/documentation/brand-guidelines) belongs to AccuWeather and appears only in its optional build.
