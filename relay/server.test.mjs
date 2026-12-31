import test from 'node:test'
import assert from 'node:assert/strict'
import { handle } from './server.mjs'

const env = { WEATHER_RELAY_TOKEN: 'local-test-only-'.repeat(3), ACCUWEATHER_API_KEY: 'provider-test-only' }
const token = 'Bearer ' + env.WEATHER_RELAY_TOKEN
const path = '/currentconditions/v1/349727'
const geo = '/locations/v1/cities/geoposition/search'
const request = (suffix, auth = token, method = 'GET') => new Request('https://weather.invalid' + suffix, {
  method, headers: { Authorization: auth }
})

test('requires a separate device credential before requesting weather', async () => {
  let calls = 0
  const get = () => { calls++ }
  assert.equal((await handle(request(path), {}, get)).status, 503)
  assert.equal((await handle(request(path, ''), env, get)).status, 401)
  assert.equal((await handle(request(path, token.slice(0, -1) + 'x'), env, get)).status, 401)
  assert.equal((await handle(request(path, token, 'POST'), env, get)).status, 405)
  for (const invalid of ['/other', geo, geo + '?q=90.01,85.00', geo + '?q=12.34,-180.01']) {
    assert.equal((await handle(request(invalid), env, get)).status, 400)
  }
  assert.equal(calls, 0)
})

test('sends only rounded coordinates and returns only the matched city', async () => {
  let received
  const response = await handle(request(geo + '?q=40.71%2C-74.01&lang=fr'), env, async (url, init) => {
    received = { url, init }
    return Response.json({ Key: '349727', LocalizedName: 'New York', Region: { ID: 'NAM' } })
  })
  assert.equal(received.url.origin, 'https://dataservice.accuweather.com')
  assert.equal(received.url.pathname, geo)
  assert.deepEqual(Object.fromEntries(received.url.searchParams), { q: '40.71,-74.01', toplevel: 'true' })
  assert.equal(received.init.headers.Authorization, 'Bearer ' + env.ACCUWEATHER_API_KEY)
  assert.equal(received.init.redirect, 'error')
  assert.deepEqual(await response.json(), { Key: '349727', LocalizedName: 'New York' })
})

test('preserves metric current conditions including zeroes', async () => {
  const data = [{
    EpochTime: 1750680000, WeatherIcon: 7, WeatherText: 'Cloudy', UVIndex: 0,
    Temperature: { Metric: { Value: 0, Unit: 'C' }, Imperial: { Value: 32, Unit: 'F' } },
    RealFeelTemperature: { Metric: { Value: -3 } }, DewPoint: { Metric: { Value: -6 } },
    Pressure: { Metric: { Value: 1016.4, Unit: 'mb' }, Imperial: { Value: 30.01, Unit: 'inHg' } },
    Visibility: { Metric: { Value: 16.1, Unit: 'km' } }, CloudCover: 0,
    Wind: { Direction: { Degrees: 0 }, Speed: { Metric: { Value: 13, Unit: 'km/h' } } },
    RelativeHumidity: 72, PrecipitationSummary: { PastHour: {} }
  }]
  const result = await handle(request(path), env, async () => Response.json(data))
  assert.equal(result.headers.get('cache-control'), 'no-store')
  const [now] = await result.json()
  assert.deepEqual(now.Temperature, { Value: 0, Unit: 'C' })
  assert.equal(now.RealFeelTemperature.Value, -3)
  assert.equal(now.Wind.Speed.Value, 13)
  assert.equal(now.Wind.Direction.Degrees, 0)
  assert.equal(now.UVIndex, 0)
  assert.deepEqual(now.Pressure, { Value: 1016.4, Unit: 'mb' })
  assert.deepEqual(now.Visibility, { Value: 16.1, Unit: 'km' })
  assert.equal(now.CloudCover, 0)
  assert.equal(now.PrecipitationSummary, undefined)
})

test('keeps hourly wind and daily air quality in small, metric responses', async () => {
  const hour = {
    EpochDateTime: 1750683600, WeatherIcon: 4, Temperature: { Value: 26, Unit: 'C' },
    Wind: { Speed: { Value: 18, Unit: 'km/h' }, Direction: { Degrees: 240 } },
    PrecipitationProbability: 15, IconPhrase: 'Mostly sunny'
  }
  let params
  const hourly = await handle(request('/forecasts/v1/hourly/12hour/349727'), env, async url => {
    params = Object.fromEntries(url.searchParams)
    return Response.json(Array(15).fill(hour))
  })
  assert.deepEqual(params, { details: 'true', metric: 'true' })
  const hours = await hourly.json()
  assert.equal(hours.length, 12)
  assert.equal(hours[0].Wind.Speed.Value, 18)
  assert.equal(hours[0].PrecipitationProbability, 15)
  assert.ok(JSON.stringify(hours).length < 3000)

  const day = {
    EpochDate: 1750680000, Temperature: { Maximum: { Value: 20 }, Minimum: { Value: 8 } },
    Day: { Icon: 3, PrecipitationProbability: 0 }, Night: { Icon: 34 },
    AirAndPollen: [{ Name: 'Tree', Category: 'Low' }, { Name: 'AirQuality', Category: 'Good' }]
  }
  const daily = await handle(request('/forecasts/v1/daily/5day/349727'), env,
    async () => Response.json({ DailyForecasts: Array(5).fill(day) }))
  const { DailyForecasts: days } = await daily.json()
  assert.equal(days.length, 5)
  assert.deepEqual(days[0].AirAndPollen, [{ Name: 'AirQuality', Category: 'Good' }])
  assert.equal(days[0].Day.PrecipitationProbability, 0)
  assert.equal(days[0].Night.Icon, 34)
  assert.ok(JSON.stringify(days).length < 2000)
})

test('keeps error status codes but never passes upstream error bodies to the watch', async () => {
  for (const status of [400, 401, 403, 404, 429]) {
    const result = await handle(request(path), env, async () => new Response('provider error', { status }))
    assert.equal(result.status, status)
    assert.deepEqual(await result.json(), {})
  }
  const invalid = await handle(request(path), env, async () => Response.json({}))
  assert.equal(invalid.status, 502)
  const unavailable = await handle(request(path), env, async () => { throw new Error('unavailable') })
  assert.equal(unavailable.status, 502)
})
