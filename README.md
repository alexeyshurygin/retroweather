# Weather Now

A personal Connect IQ weather widget for the Garmin Forerunner 935 and related watches. It uses [AccuWeather Core Weather](https://developer.accuweather.com/core-weather) and follows the [Forerunner 965 weather screens](https://support.garmin.com/en-US/?faq=Mxs4eRXzRdAYJ0h7yyWaj9). Five pages cover current conditions, hourly and daily forecasts, a temperature and precipitation graph, and outdoor conditions.

![Forerunner 935 compact layout with current weather, hourly rain bars, daily highs and lows, a 12-hour chart and outdoor conditions](docs/fr935.png)

![Forerunner 965 detailed layout with hourly winds, daytime precipitation probabilities and an air quality category](docs/fr965.png)

The previews use sample data, simulated drawing commands and Garmin font measurements. Text rendering and colors may vary on a watch. The upper row illustrates compact responses, the lower row detailed responses. The offline demo includes all example fields.

## Choose the watch

Garmin's [Connect IQ list](https://developer.garmin.com/connect-iq/compatible-devices/) has no Forerunner 635 target. Check the model on the watch or in Garmin Express before installing. Each model needs its own build.

| Watch | Build target | Display | Default forecast |
| --- | --- | --- | --- |
| Forerunner 935 | `fr935` | 240 × 240 | Compact |
| Forerunner 630, 235, 735XT | `fr630`, `fr235`, `fr735xt` | 215 × 180 | Compact |
| Forerunner 645 | `fr645` | 240 × 240 | Compact |
| Forerunner 645 Music | `fr645m` | 240 × 240 | Detailed |
| Forerunner 965 | `fr965` | 454 × 454 | Detailed, with a cached glance |

## Build and install

Use Python 3.9+, Java and the [Garmin Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/). Install the matching device profile in SDK Manager. The build script checks `CIQ_HOME`, `.local/garmin/sdk`, SDK Manager's selection, then `PATH`. It uses `CIQ_DEVELOPER_KEY` for an existing DER signing key or generates `.local/developer_key.der` using OpenSSL. Back up this file for future builds.

From the repository root, substitute your target for `fr935`.

```sh
# Start directly with clearly labeled sample data. No phone, GPS or key needed.
python3 scripts/build.py fr935 --demo

# Build a personal watch file for live weather.
python3 scripts/build.py fr935 --live
```

For live data, get a [Core Weather API key](https://developer.accuweather.com/documentation/authentication) with access to locations, current conditions, the 12-hour forecast and the 5-day forecast. Check [plan limits and pricing](https://developer.accuweather.com/pricing) before use. Enter just the key at the hidden prompt. The script also accepts `ACCUWEATHER_API_KEY` or a one-line `.local/accuweather.key` file. Omit the word `Bearer`.

| Build | Signed file | Behavior |
| --- | --- | --- |
| `--demo` | `build/demo/fr935/WEATHER.PRG` | Offline preview |
| `--live` | `build/private/fr935/WEATHER.PRG` | AccuWeather over Garmin Connect |
| No flags | `build/fr935/WEATHER.PRG` | Empty settings, press START to preview |

**Keep the live file private.** It contains the API key. The compiler's temporary settings and intermediate files are removed after the build. Do not publish a personalized build, commit a key, or share your signing key.

To get the full forecast fields on a 935 and keep the AccuWeather key on your own server, see the [optional relay](relay/README.md). The standard build talks directly to AccuWeather.

1. Connect the watch to your computer with a data-capable USB cable. On a Mac, a watch using MTP may need an MTP file transfer app.
2. [Copy the chosen `WEATHER.PRG` into `GARMIN/APPS`](https://forums.garmin.com/developer/connect-iq/f/discussion/419051/sideloading-on-a-watch/2060657) on the matching watch. Eject it safely and disconnect. Builds have the same app ID, so install one variant at a time.
3. Open **Weather Now** in the widget loop. On the 965, add the glance if needed and open it for the first update. For live data keep Garmin Connect paired and online. Go outdoors for a GPS fix if requested.

To use a fixed location, supply its AccuWeather location key and an optional display name. A city name by itself cannot select a location. The example uses New York City.

```sh
python3 scripts/build.py fr935 --live --location-key 349727 --city 'New York' --units imperial
```

`--units` accepts `auto` (watch temperature setting), `metric` (°C and km/h) or `imperial` (°F and mph). The 12/24-hour format and timezone always follow the watch. A distant fixed location can therefore display different hours and day boundaries from its local time.

## Controls

| Action | Result |
| --- | --- |
| START or tap the older watch's main widget | Enter the interactive pages. UP/DOWN still scroll the system widget loop outside this view. |
| UP/DOWN or vertical swipe | Move between the five pages. |
| START or tap on Hourly | Cycle the available four-hour groups. White ticks show the active group. |
| Hold MENU, or press START on another interactive page | Refresh, acquire a new GPS fix, switch units or open AccuWeather on the phone. Available actions depend on configuration. |
| BACK | Close the menu or return to the widget loop. |

## Reading the forecast

- The droplet shows the earliest available hourly chance of precipitation. The middle pair shows today's high and low. Wind labels give the source direction and speed. The arrow points downwind.
- Daily shows the next four days. The trend uses an amber temperature line and blue bars scaled from 0 to 100% precipitation probability.
- On 64 KiB watches, detailed multiday responses exceed the available memory. Compact mode shows the night icon when the daytime precipitation probability is absent, and a rain-chance bar in place of unavailable hourly wind. Missing values appear as dashes.
- The last page shows the daily air quality category if supplied, otherwise the current weather description. It includes dew point, UV index and humidity, with humidity on the left gauge and UV on the right. The backgrounds and icons are drawn or generated for the watch. Animated skies and Garmin's radar map are outside this widget.
- Live screens show the [AccuWeather logo](https://developer.accuweather.com/documentation/brand-guidelines). Tap the logo on a touchscreen or use **AccuWeather.com** in the menu. The logo belongs to AccuWeather. This is an independent widget.

## Updates and troubleshooting

On opening, the widget checks current conditions after 20 minutes, hourly data after one hour and daily data after three hours or a date change. A new location typically needs one location lookup and three weather requests. **Refresh** requests all three again. There is no periodic background polling. The 965 glance reads the last saved observation and does not start GPS or a network request.

The watch sends a last known position rounded to two decimal places to AccuWeather through [Garmin Connect's HTTPS bridge](https://developer.garmin.com/connect-iq/articles/core-topics/HTTPS.html). A matching location lookup is reused for up to a week. **Update GPS** requests a new fix for up to 45 seconds. Fixed-location mode skips GPS and location lookup.

A failed section retains its last valid results. Saved sections are reused for up to 24 hours, and elapsed forecast hours are skipped. When the bridge reports a response is too large, the widget retries a detailed request once in compact form.

| Message | What to check |
| --- | --- |
| Set API key | Build with `--live`. START opens a temporary offline preview. |
| Check phone / Timed out | Check Bluetooth, Garmin Connect and the phone's internet connection, then refresh. |
| No GPS fix | Move outdoors and choose **Update GPS**, or build with a fixed location. |
| Check key / plan, Check API key or Check API plan | Verify the key and Core Weather subscription. Garmin may collapse an API error body into a generic response error. |
| API limit | Wait for the quota to reset before refreshing. |
| Check location / City not found | Verify the location key or refresh the GPS fix. |

## Development

```sh
python3 scripts/build.py fr935 --test
python3 scripts/build.py fr965 --demo --simulate
```

The simulator requires a graphical session. The tests use separate app storage and controlled API replies. They cover response parsing, units, time formatting, cache expiry, GPS rounding, authorization failures, oversized replies, interrupted refreshes and navigation. Standard `monkey.jungle` builds also work without private settings. SDK 9.3.1 reports legacy property API warnings on the 235 and 630, and implicitly adds the 965 app entry point to its glance.
