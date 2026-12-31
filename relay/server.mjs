// Optional personal relay. Only the four AccuWeather routes the watch needs
// are accepted. All other fields are discarded before Garmin sees the JSON.
import { timingSafeEqual } from 'node:crypto'
import { createServer } from 'node:http'
import { pathToFileURL } from 'node:url'

const origin = 'https://dataservice.accuweather.com'
const locationPath = '/locations/v1/cities/geoposition/search'
const forecastPath = /^\/(currentconditions\/v1|forecasts\/v1\/(?:daily\/5day|hourly\/12hour))\/([a-zA-Z0-9._:-]{1,40})$/

function upstream(input) {
  const url = new URL(origin)
  url.pathname = input.pathname
  if (input.pathname === locationPath) {
    const q = input.searchParams.get('q')
    if (!q || !/^-?\d{1,2}\.\d{2},-?\d{1,3}\.\d{2}$/.test(q)) return
    const [lat, lon] = q.split(',').map(Number)
    if (Math.abs(lat) > 90 || Math.abs(lon) > 180) return
    url.searchParams.set('q', q)
    url.searchParams.set('toplevel', 'true')
    return { url, type: 'location' }
  }
  const match = input.pathname.match(forecastPath)
  if (!match) return
  const type = match[1].split('/')[2] || 'current'
  url.searchParams.set('details', input.searchParams.get('details') === 'false' ? 'false' : 'true')
  if (type !== 'current') url.searchParams.set('metric', 'true')
  return { url, type }
}

function measure(value) {
  const v = value?.Metric ?? value
  return v && { Value: v.Value, Unit: v.Unit }
}

function conditions(row) {
  return {
    WeatherIcon: row.WeatherIcon,
    Temperature: measure(row.Temperature),
    Wind: row.Wind && {
      Speed: measure(row.Wind.Speed),
      Direction: { Degrees: row.Wind.Direction?.Degrees }
    }
  }
}

function daily(day) {
  const air = day.AirAndPollen?.find(entry => ['AirQuality', 'Air Quality'].includes(entry?.Name))
  return {
    EpochDate: day.EpochDate,
    Temperature: {
      Maximum: measure(day.Temperature?.Maximum),
      Minimum: measure(day.Temperature?.Minimum)
    },
    Day: { Icon: day.Day?.Icon, PrecipitationProbability: day.Day?.PrecipitationProbability },
    Night: { Icon: day.Night?.Icon },
    AirAndPollen: air && [{ Name: air.Name, Category: air.Category }]
  }
}

function reduce(type, data) {
  switch (type) {
    case 'location':
      return { Key: data.Key, LocalizedName: data.LocalizedName }
    case 'current':
      return data.slice(0, 1).map(row => ({
        ...conditions(row),
        EpochTime: row.EpochTime,
        WeatherText: row.WeatherText,
        RealFeelTemperature: measure(row.RealFeelTemperature),
        RelativeHumidity: row.RelativeHumidity,
        DewPoint: measure(row.DewPoint),
        UVIndex: row.UVIndex,
        Pressure: measure(row.Pressure),
        Visibility: measure(row.Visibility),
        CloudCover: row.CloudCover
      }))
    case 'hourly':
      return data.slice(0, 12).map(row => ({
        ...conditions(row),
        EpochDateTime: row.EpochDateTime,
        PrecipitationProbability: row.PrecipitationProbability
      }))
    case 'daily':
      return { DailyForecasts: data.DailyForecasts.slice(0, 5).map(daily) }
  }
}

function json(status, body = {}) {
  return Response.json(body, { status, headers: { 'Cache-Control': 'no-store' } })
}

export async function handle(request, env, get = fetch) {
  const { WEATHER_RELAY_TOKEN: token, ACCUWEATHER_API_KEY: key } = env
  if (!key || !token || token === key || !/^[a-zA-Z0-9_-]{32,160}$/.test(token)) return json(503)
  if (request.method !== 'GET') return json(405)
  const expected = Buffer.from('Bearer ' + token)
  const received = Buffer.from(request.headers.get('authorization') ?? '')
  if (expected.length !== received.length || !timingSafeEqual(expected, received)) return json(401)
  const route = upstream(new URL(request.url))
  if (!route) return json(400)
  try {
    const result = await get(route.url, {
      headers: { Authorization: 'Bearer ' + key, Accept: 'application/json' },
      redirect: 'error',
      signal: AbortSignal.timeout(10000)
    })
    if (!result.ok) {
      return json([400, 401, 403, 404, 429].includes(result.status) ? result.status : 502)
    }
    return json(200, reduce(route.type, await result.json()))
  } catch {
    return json(502)
  }
}

// Run behind an HTTPS reverse proxy on the same host. Keep GPS coordinates
// and credentials out of logs. There is no server-side data store.
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const port = Number(process.env.PORT || 8787)
  createServer(async (req, res) => {
    try {
      const request = new Request('http://localhost' + req.url, {
        method: req.method, headers: { authorization: req.headers.authorization || '' }
      })
      const result = await handle(request, process.env)
      res.writeHead(result.status, Object.fromEntries(result.headers))
      res.end(await result.text())
    } catch {
      res.writeHead(400, { 'Content-Type': 'application/json' }).end('{}')
    }
  }).listen(port, '127.0.0.1', () => console.log('Forecast relay listening on loopback port ' + port))
}
