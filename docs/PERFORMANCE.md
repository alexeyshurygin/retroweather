# RetroWeather startup and page turns

These are Connect IQ 9.3.1 simulator measurements on an Apple silicon Mac. They cannot establish whether a physical Forerunner displays a forecast in under 10 ms. Use [Bench and Lab](../README.md#measuring-startup-and-navigation) for the corresponding on-watch measurements.

## Results

Each arrow compares the previous version (`d4fb20f`) with the optimized version. Times are in milliseconds. The last column counts page turns strictly below 10 ms out of 60.

| Forerunner | Sky | Median cached open | Median turn | 95th percentile turn | Slowest turn | Turns under 10 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 935 | Overcast | 3 → 3 | 1 → 1 | 2 → 2 | 3 → 3 | 60 → 60 |
| 965 | Overcast | 202 → 11 | 22 → 0 | 200 → 1 | 203 → 1 | 0 → 60 |
| 935 | Partly sunny | 4 → 4 | 1 → 1 | 3 → 2 | 3 → 2 | 60 → 60 |
| 965 | Partly sunny | 20 → 11 | 18 → 0 | 27 → 1 | 28 → 1 | 0 → 60 |

The two skies matter because the previous 965 renderer already had a sunny bitmap. For overcast weather it drew 101 overlapping circles to make the background. The new 965 renderer draws one image for each sky and prepares adjacent pages after the visible page is finished. A prepared page can be attached within one millisecond tick. A reading of zero means that both samples fell in the same tick.

The 935 has much less memory and continues to draw on demand. Its cached simulator times changed little. The widget now checks GPS and initiates phone requests after the first draw, and START opens the detail view without sliding a second copy of the same page onto the screen. The benchmark uses a fixed location with a fresh forecast, so it does not measure the effect of waiting for a position or a network request.

Pre-rendering increases the signed program size. With the default Open-Meteo settings, the 965 build grew from 51,916 to 148,956 bytes and the 935 build grew from 45,420 to 46,380 bytes. Any additional time the firmware takes to load those resources before app initialization falls outside the measurements.

## Page memory on the 965

The 965 requests [16-bit layers](https://developer.garmin.com/connect-iq/api-docs/Toybox/WatchUi/Layer.html#initialize-instance_function). Garmin lists `colorDepth` as a hidden option. In the simulator, a fourth default layer exceeded the graphics pool. Six 16-bit pages fit. The widget prepares one neighbor at a time, keeping pages as you approach them. If compact allocation fails, it reuses up to three pages. If that also fails, it draws on demand. Changes to data, units, the first visible hour, reading age or air quality expiration invalidate the prepared pages as needed.

A separate 965 stress check used 14 cycles of six forward and six reverse turns. The interval for each cycle was 250, 150, 115, 95, 80, 75, 70, 65, 55, 50, 50, 75, 120 and 200 ms, respectively. The slowest of the 168 input-to-draw measurements was 2 ms. One timer fired 13 ms late. Even when callbacks are quick, other work can delay the next input. The native tests also force the three-page and no-layer paths.

## How the comparison was run

- Five fresh simulator launches per build, sky and model. Each pair used the same fixture. The order of the two builds alternated between pairs. The compiler used release mode and `-O 3z`.
- Each launch saved one current observation, five days, twelve hours and an air quality reading in isolated storage. The standard [benchmark](../scripts/timing/Benchmark.mc) uses icon 7 and “Overcast”. The sunny comparison changed the current icon to 3 and the phrase to “Partly sunny”.
- The previous version used the same timer and input harness with its original drawing and navigation code. Both builds bypassed the 965 glance. The 935 entered details with START, which is recorded separately.
- The benchmark turned forward six times at 250 ms intervals and back six times at 75 ms intervals. The forward sequence visits Hourly, Daily, Trend, Air Quality, Pressure and Now. The reverse sequence visits Pressure, Air Quality, Trend, Daily, Hourly and Now. The 95th percentile uses the nearest rank among the 60 turns in each group.
- The [individual runs](benchmark.csv) include the largest delay of a scheduled page-turn timer. This helps identify a blocked event loop. The delay is separate from the time spent handling a turn.

## What the clock includes

Bench starts its clock after writing the fixture, before opening the saved forecast. Lab starts its clock at app initialization and can measure a real connection and a cold cache. A page turn starts at the input handler. Both clocks stop at the end of the corresponding draw callback. The code measures neither firmware startup before app initialization nor input queuing, final layer composition or panel refresh.

To check visible latency, record the button and screen together at high frame rate. Count frames from the press to the first legible weather or the completed next page. At 240 frames per second, one frame is about 4.2 ms. A measurement close to 10 ms needs a faster camera to distinguish the threshold reliably. Keep first installation, cached launches and already-open page turns separate.
