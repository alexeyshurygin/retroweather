# RetroWeather startup and navigation

These results come from the Connect IQ 9.3.1 simulator on an Apple silicon Mac. **The under-10-ms target is unverified on both physical watches.** The simulator showed very little difference in 935 startup. A user also reported little visible difference between the public build and beta 1.1 on both watches.

## Why the 965 renderer changed

Beta 1.1 sometimes showed a black screen or an IQ error on a physical 965 after leaving Now, in both preview and normal use. The [earlier simulator runs](PERFORMANCE-1.1.md) timed the attachment of pre-rendered layers. They could pass even when the watch failed to display a page. We do not have a device exception report confirming the cause.

Version 1.2 removes the offscreen page layers and their preparation timer. Every page draws into the display supplied to the widget. The 965 keeps its static skies, icons and bitmap fonts. It now measures the font it will actually draw and skips decoding oversized temperature glyphs. The 935 still draws on demand.

Both devices can initially validate just the current conditions, today's row and the next hour of a saved Open-Meteo forecast. If the date or hour has rolled over, the widget searches the full section immediately. It validates deferred rows before refresh, a page that needs them or a save. The storage format is unchanged.

## Comparing the public build with 1.2

The [individual runs](benchmark-direct.csv) marked `alternating` compare public code at `d4fb20f` with the direct renderer. Each row below covers four fresh simulator processes with twelve turns each. All times are milliseconds. The last column counts turns strictly below 10 ms.

| Forerunner | Sky | Build | Median open | Median turn | 95th percentile turn | Worst turn | Under 10 ms |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| 935 | Overcast | Public | 3.5 | 1 | 8 | 8 | 48/48 |
| 935 | Overcast | 1.2 | 3 | 1 | 2 | 2 | 48/48 |
| 935 | Partly sunny | Public | 4 | 1 | 2 | 3 | 48/48 |
| 935 | Partly sunny | 1.2 | 4 | 1 | 2 | 3 | 48/48 |
| 965 | Overcast | Public | 197 | 20.5 | 197 | 199 | 0/48 |
| 965 | Overcast | 1.2 | 9 | 7 | 8 | 9 | 48/48 |
| 965 | Partly sunny | Public | 20 | 19 | 26 | 28 | 0/48 |
| 965 | Partly sunny | 1.2 | 9 | 7 | 9 | 10 | 47/48 |

The [benchmark](../scripts/timing/Benchmark.mc) starts its clock after seeding current conditions, five days, twelve hours and air quality. It launches the full widget with a fixed location and a fresh cache. It skips the 965 glance. START on the 935 opens the details view and is recorded separately. It goes forward through Hourly, Daily, Trend, Air Quality, Pressure and Now at 250 ms intervals, then in reverse at 75 ms intervals. Each pair alternates the order of the two builds. Both used the same harness with release optimization `-O 3z`. The sky fixture used current icon 7 or 3. Percentiles use nearest rank.

On the 935, both builds took 4 ms to open a partly sunny forecast in every alternating run. On the 965, 8 of 8 opens in 1.2 took less than 10 ms. One scheduled callback in 1.2 on the 965 was 16 ms late, before the input handler started. A quick draw can still follow a noticeable wait.

The CSV also includes all results from an earlier series marked `separate`. The builds ran in separate groups and other SDK exports overlapped part of the 1.2 series. On the 965, five of six opens and only 15 of 72 turns in 1.2 took less than 10 ms. The slowest turn took 19 ms. The same build on the 935 had six opens in 3–4 ms, all 72 turns under 10 ms and one START of 9 ms. Host workload and scheduling can affect these small samples.

## Repeated navigation

An instrumented beta ran 14 cycles of six forward and six reverse turns in each mode. The [raw data](benchmark-rapid.csv) lists the requested interval for each cycle, from 50 to 250 ms, and separate input-to-draw and drawing times. The harness checked the page index and completed frame count after every turn. All 672 turns completed. These runs used a saved fixture and Demo. They do not exercise physical buttons or check pixels on the panel.

| Forerunner | Mode | Median turn | 95th percentile turn | Worst turn | Under 10 ms |
| --- | --- | ---: | ---: | ---: | ---: |
| 935 | Saved | 1 | 1 | 2 | 168/168 |
| 935 | Demo | 1 | 1 | 2 | 168/168 |
| 965 | Saved | 7 | 8 | 9 | 168/168 |
| 965 | Demo | 8 | 16 | 19 | 94/168 |

The [965 regression tests](../source-965/DirectPageTest.mc) also check that each page sends the expected text to its display without attaching layers. The public and updated builds matched on 178 text draws per watch across 19 layouts, plus 174 draws per watch in a second pass with temperatures from −100° to 122°. These checks compare text, alignment, position and measured dimensions. They do not compare every pixel of the artwork.

In four additional runs the simulator delivered a forecast fixture while Hourly was open and its air-quality response on Daily. Both devices completed the page sequence and cycled through all three hourly groups with either a stale forecast or an empty cache at startup. The responses were injected locally, so these runs give no information about phone or network latency.

## 1.3 native font restoration

The 1.3 build restores system fonts used by public 1.0. In a local simulator comparison, the 935 and 965 each matched public 1.0 on 178 text draws across 19 layouts and 174 additional draws covering temperature extremes, with no differences in the recorded text layout. The 965 can prepare the next forecast when navigation pauses, but it never attaches an offscreen layer: it copies retained pixels only if the resource still has cached contents and the forecast is fresh. Otherwise it draws directly.

In two controlled simulator runs of the 965 with 150 ms navigation intervals, 12 turns per run, cached startup took 15 ms in each run and the median input-to-draw time was 8 and 8.5 ms respectively. The corresponding direct-draw comparison had medians of 16.5 and 17 ms. Shorter input intervals can outrun preparation, and system-font rendering costs more than the 1.2 bitmap approach. These are simulator measurements, not physical watch latency.

## Repeating the checks

Run the standard overcast benchmark in the project environment.

```sh
python3 scripts/build.py fr935 --benchmark
python3 scripts/build.py fr965 --benchmark
```

On the private 1.3 build, load a forecast, close and reopen the widget, then turn through all six pages in both directions. On the 935, press START for details first. Select **MENU → Beta 1.3 timings**. See the [timing guide](../README.md#measuring-startup-and-navigation) for the readings. Time an empty cache separately. Only the Weather reading requires a forecast to be on screen.

A turn starts in the input handler and ends when the draw callback finishes. A zero means both samples fell in one timer tick. A delayed timer is reported separately. The beta clock starts at app initialization and cannot measure firmware loading before that, queued button events or presentation after drawing. For visible latency, record the button and display together with a high-speed camera. At 240 frames per second each frame covers about 4.2 ms, so a result near 10 ms needs a faster recording to resolve.
