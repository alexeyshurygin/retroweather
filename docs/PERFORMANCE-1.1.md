# Historical results for RetroWeather beta 1.1

The layer-based renderer described below was retired after reports of black screens on a physical Forerunner 965. See the [current results](PERFORMANCE.md) for the direct renderer.

These are Connect IQ 9.3.1 simulator measurements on an Apple silicon Mac. They cannot establish whether a physical Forerunner displays a forecast in under 10 ms. Use [Bench and Lab](../README.md#measuring-startup-and-navigation) for the corresponding on-watch measurements.

The 935 opened saved weather in 3–4 ms in the initial comparison. In the 965 follow-up the glance took 8–9 ms. The full forecast took 10 ms in ten runs and 11 ms in eight. **None of those 18 full opens finished below 10 ms.** All 216 page and hourly-group changes in the updated build finished within 3 ms. These timings end at the draw callback.

## Initial comparison

Each arrow compares the previous version (`d4fb20f`) with the first optimization (`3ea75f8`). Times are in milliseconds. The last column counts page turns strictly below 10 ms out of 60.

| Forerunner | Sky | Median cached open | Median turn | 95th percentile turn | Slowest turn | Turns under 10 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 935 | Overcast | 3 → 3 | 1 → 1 | 2 → 2 | 3 → 3 | 60 → 60 |
| 965 | Overcast | 202 → 11 | 22 → 0 | 200 → 1 | 203 → 1 | 0 → 60 |
| 935 | Partly sunny | 4 → 4 | 1 → 1 | 3 → 2 | 3 → 2 | 60 → 60 |
| 965 | Partly sunny | 20 → 11 | 18 → 0 | 27 → 1 | 28 → 1 | 0 → 60 |

The two skies matter because the previous 965 renderer already had a sunny bitmap. For overcast weather it drew 101 overlapping circles to make the background. The new 965 renderer draws one image for each sky and prepares adjacent pages after the visible page is finished. A prepared page can be attached within one millisecond tick. A reading of zero means that both samples fell in the same tick.

The 935 has much less memory and continues to draw on demand. Its cached simulator times changed little. The widget now checks GPS and initiates phone requests after the first draw, and START opens the detail view without sliding a second copy of the same page onto the screen. The benchmark uses a fixed location with a fresh forecast, so it does not measure the effect of waiting for a position or a network request.

Pre-rendering increases the signed program size. With the default Open-Meteo settings, the 965 build grew from 51,916 to 148,956 bytes in `3ea75f8` and the 935 build grew from 45,420 to 46,380 bytes. The follow-up builds are 152,492 bytes on the 965 and 46,412 bytes on the 935. Any additional time the firmware takes to load those resources before app initialization falls outside the measurements.

## Glance and full widget on the 965

The glance in the widget list and the full forecast start independently. The glance now uses the same bitmap digits and text as the full app, including a degree symbol in the large temperature font. It falls back to Garmin's system font for text outside the supplied character set. The full forecast starts with small subsets of the glyphs used for apparent temperature, rain chance and wind.

Five fresh simulator processes displayed the saved glance in **8, 9, 8, 9 and 8 ms**. The earlier renderer took **10, 11, 11, 11 and 11 ms**. Each test displayed 73° and Overcast from app storage. About 7 ms passed before the first draw callback. The updated callback took 1 ms. These tests used separate runs of the two builds. The simulator sometimes cleared app storage on install. Only launches with the saved observation qualified. A first launch showing “Open to update” measures an empty state.

The Lab build displays the first glance time directly on the glance. Open the full widget and hold MENU for the separate foreground measurements.

## Navigation with saved weather on the 965

Each row compares `3ea75f8` with the follow-up changes. Times are in milliseconds. Each build ran three times per case, alternating order between pairs, with twelve turns per run. A time of 10 ms misses a strict under-10-ms threshold.

| Case | Median open | Median turn | 95th percentile turn | Slowest turn | Turns under 10 ms out of 36 | Largest timer delay |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fresh saved forecast | 11 → 10 | 0 → 0 | 1 → 1 | 1 → 1 | 36 → 36 | 3 → 4 |
| Phone offline | 11 → 11 | 7 → 0 | 8 → 1 | 8 → 1 | 36 → 36 | 2 → 3 |
| Phone request pending | 11 → 10 | 7 → 0 | 8 → 1 | 8 → 1 | 36 → 36 | 3 → 3 |
| All sections stale | 11 → 10 | 7 → 0 | 8 → 1 | 8 → 1 | 36 → 36 | 3 → 3 |
| Hourly groups | 11 → 10 | 6 → 0 | 7 → 1 | 8 → 3 | 36 → 36 | 2 → 2 |
| Hourly groups, phone offline | 11 → 11 | 6 → 0 | 8 → 1 | 9 → 2 | 36 → 36 | 3 → 2 |

The [individual follow-up runs](benchmark-965.csv) used the overcast fixture and normal delegate methods. The offline tests returned a simulated connection error. The pending request test held the response open. Both used a current reading 1,411 seconds old. In the all-stale case, the hourly and daily forecasts were also expired and the first hour had passed. These cases exercised the cached forecast, without contacting a live service.

The first four rows used the same forward and reverse page sequence as the initial comparison. For the last two rows the benchmark opened Hourly and then called the START handler twelve times to cycle through the four-hour groups. It waited 220 ms between presses in the first half and 80 ms in the second half. Timer delay records how late a scheduled callback ran. It is separate from the duration of the input handler and draw callback.

## Navigation with saved weather on the 935

The [935 follow-up](benchmark-935.csv) repeated the first four cases above with the updated widget. Each case ran three times, with START followed by six forward and six reverse turns. All 12 saved forecasts opened in 3–4 ms. START took 0–1 ms. Across 144 page changes, the median was 1 ms, the 95th percentile was 2 ms and the slowest turn took 5 ms.

One scheduled callback fired 11 ms late in a fresh forecast run. The next page took 5 ms from input handler to draw, putting the combined delay at 16 ms. The other 143 page timers fired within 4 ms of schedule. This is one reason a fast draw alone cannot guarantee the same time from a physical button press.

Two additional runs of the rapid scrolling sequence described below measured 336 more page turns on the 935. The slowest turn took 3 ms. The largest timer delay was 3 ms and the largest sum of timer delay and the following turn was 5 ms.

## Regression checks

The comparison uses `d4fb20f`, the last commit before the startup changes. All 178 text draws per device across 19 layouts on the 935 and 965 retained their content, positions and measured dimensions. This comparison covers the text layout, not pixel differences in the bitmap artwork. The simulator also restored forecasts written by the cache code from `f579581` and `d4fb20f` on both devices. It kept all twelve hours, five days, air quality and unit preferences. The older ten-field observation still triggers a refresh to fill in pressure, visibility and cloud cover.

## Page memory on the 965

The 965 requests [16-bit layers](https://developer.garmin.com/connect-iq/api-docs/Toybox/WatchUi/Layer.html#initialize-instance_function). Garmin lists `colorDepth` as a hidden option. In the simulator, a fourth default layer exceeded the graphics pool. Six 16-bit pages fit. The widget prepares one neighbor at a time. The six pages and two additional hourly groups share that budget. If compact allocation fails, the widget reuses up to three pages. If that also fails, it draws on demand.

Saved forecasts can stay prepared while the phone is offline or a request is in progress. Data, settings and request state changes invalidate those pages. The widget also checks the first visible hour, the local day, the age shown on each section and air quality expiration before reusing a page. Garmin [composes the layer stack](https://developer.garmin.com/connect-iq/api-docs/Toybox/WatchUi/View.html#addLayer-instance_function) after the app attaches a prepared page.

A separate 965 stress check used 14 cycles of six forward and six reverse turns. The interval for each cycle was 250, 150, 115, 95, 80, 75, 70, 65, 55, 50, 50, 75, 120 and 200 ms, respectively. At `3ea75f8` the slowest of the 168 input-to-draw measurements was 2 ms and one timer fired 13 ms late. Repeating the same sequence after the follow-up changes gave a maximum of 3 ms per turn and 4 ms of timer delay. The native tests also exercise the three-page fallback, partial graphics memory and direct drawing with no layers.

## How the initial comparison was run

- Five fresh simulator launches per build, sky and model. Each pair used the same fixture. The order of the two builds alternated between pairs. The compiler used release mode and `-O 3z`.
- Each launch saved one current observation, five days, twelve hours and an air quality reading in isolated storage. The standard [benchmark](../scripts/timing/Benchmark.mc) uses icon 7 and “Overcast”. The sunny comparison changed the current icon to 3 and the phrase to “Partly sunny”.
- The previous version used the same timer and input harness with its original drawing and navigation code. Both builds bypassed the 965 glance. The 935 entered details with START, which is recorded separately.
- The benchmark turned forward six times at 250 ms intervals and back six times at 75 ms intervals. The forward sequence visits Hourly, Daily, Trend, Air Quality, Pressure and Now. The reverse sequence visits Pressure, Air Quality, Trend, Daily, Hourly and Now. The 95th percentile uses the nearest rank among the 60 turns in each group.
- The [individual runs](benchmark.csv) include the largest delay of a scheduled page-turn timer. This helps identify a blocked event loop. The delay is separate from the time spent handling a turn.

## What the clock includes

Bench starts its clock after writing the fixture, before opening the saved forecast. Lab starts its clock at app initialization and can measure a real connection and a cold cache. A page turn starts at the input handler. Both clocks stop at the end of the corresponding draw callback. The code measures neither firmware startup before app initialization nor input queuing, final layer composition or panel refresh.

Lab is available over USB or through its own [private beta package](../README.md#measuring-startup-and-navigation). When multiple inputs arrive before the same draw, Lab now retains the first timestamp and reports the number of extra inputs under Merged. A simulator check deliberately sent two hourly-group changes 3 ms apart before letting the view redraw. Both profiles advanced two groups and counted one draw. Including the artificial gap, the 935 reported 4 ms and the 965 reported 10 ms. This check is separate from the single-input measurements above.

To check visible latency, record the button and screen together at high frame rate. Count frames from the press to the first legible weather or the completed next page. At 240 frames per second, one frame is about 4.2 ms. A measurement close to 10 ms needs a faster camera to distinguish the threshold reliably. Keep first installation, cached launches and already-open page turns separate.
