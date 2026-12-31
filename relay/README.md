# Optional AccuWeather relay

The [standard Open-Meteo widget](../README.md) gets detailed forecasts directly, including on a 64 KiB watch. It needs no relay or API key.

This Node.js relay is for the optional AccuWeather build. It keeps the provider key on your server and sends only the fields the watch displays. It lets a 935 show hourly winds, daily rain chances and a daily air quality category when AccuWeather supplies them.

| Synthetic detailed response | Input | Sent to the watch |
| --- | ---: | ---: |
| Current conditions | 4,086 bytes | 298 bytes |
| Five days | 19,654 bytes | 1,175 bytes |
| Twelve hours | 18,023 bytes | 2,219 bytes |

These are example JSON sizes from simulator testing. Real responses vary. The relay does not change which AccuWeather subscription you need or reduce the number of weather requests.

## Server

Use Node.js 22 or later. There are no packages to install. To test the relay without any external requests, run `node --test relay/server.test.mjs` from the project root.

1. Generate a separate device token locally. Store it privately and copy it to your server's secret manager. Running this command again replaces the token, which requires a new watch build.

   ```sh
   mkdir -p .local
   (umask 077 && openssl rand -hex 32 > .local/relay.token)
   ```

2. Set the server process environment variables `ACCUWEATHER_API_KEY` and `WEATHER_RELAY_TOKEN` to the provider key and the new device token respectively. Use just their values, without a Bearer prefix.
3. Start `node relay/server.mjs`. The process listens on `127.0.0.1:8787`, or the port in `PORT`. Place it behind an HTTPS reverse proxy on the same host using a trusted certificate. Forward the path, query and Authorization header unchanged. Disable request logging for coordinates and credentials. Configure request limits to protect your plan quota.

The relay accepts only the watch's current, hourly, daily and location lookup requests. It forwards those to AccuWeather over HTTPS. It sends no device token upstream and stores no data. Using a fixed location skips GPS lookups. Use a server you control because it can see the location requests. Nothing is deployed automatically.

## Watch

Build using the HTTPS origin of your own server, with no path or query. Replace the example hostname.

```sh
python3 scripts/build.py fr935 --relay-url https://weather.example.org
```

The script reads `WEATHER_RELAY_TOKEN` or `.local/relay.token`. It writes `build/relay/fr935/WEATHER.PRG`. Install it as described in the [widget setup](../README.md#build-and-install). Treat the file as private because the device token authorizes use of your AccuWeather subscription. To revoke access, rotate the token on the server.
