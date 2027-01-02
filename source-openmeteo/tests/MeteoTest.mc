import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;
import Toybox.Position;

// The fixture has the parallel arrays returned by /v1/forecast. Avoid a
// network dependency and keep the timestamps relative to the simulator clock.
(:test)
module MeteoFixture {
    function weather(now) {
        var offset = -18000;
        var midnight = now-(now+offset)%86400;
        var hour = now-now%3600;
        var list = [];
        for (var j = 0; j < 13; ++j) { list.add(hour+j*3600); }
        return {
            "utc_offset_seconds"=>offset,
            "current"=>{"time"=>now, "temperature_2m"=>-5.4, "apparent_temperature"=>-11,
                "relative_humidity_2m"=>93, "dew_point_2m"=>-6, "uv_index"=>0,
                "pressure_msl"=>1013.25, "visibility"=>16500, "cloud_cover"=>48,
                "wind_speed_10m"=>16.1, "wind_direction_10m"=>225, "is_day"=>0, "weather_code"=>2},
            "hourly"=>{
                "time"=>list,
                "temperature_2m"=>[-6,-5,-5,-5,-4,-4,-4,-4,-5,-6,-7,-7,-8],
                "weather_code"=>[2,3,45,51,56,61,67,71,73,85,95,77,0],
                "precipitation_probability"=>[95,0,10,15,20,20,25,35,40,55,80,75,70],
                "wind_speed_10m"=>[3,16,5,6,7,8,9,10,11,12,13,14,15],
                "wind_direction_10m"=>[15,270,150,160,170,180,190,200,210,220,230,240,250],
                "is_day"=>[0,0,0,1,1,1,1,1,1,1,0,0,0]
            },
            "daily"=>{
                "time"=>[midnight,midnight+86400,midnight+172800,midnight+259200,midnight+345600],
                "temperature_2m_max"=>[-3,0,2,-1,1],
                "temperature_2m_min"=>[-9,-6,-5,-11,-8],
                "weather_code"=>[71,73,75,77,85],
                "precipitation_probability_max"=>[95,10,25,65,75]
            }
        };
    }

    function air(now, index) {
        return {"current"=>{"time"=>now, "us_aqi"=>index}};
    }

    // Use the same instant for parsing, persisting and restoring at an
    // hour boundary. A real response can arrive in the following hour.
    function saveForecast(now) {
        var key = "40.71,-74.01";
        var sample = weather(now) as Lang.Dictionary;
        var data = new WeatherStore();
        data.key = key;
        data.offset = sample["utc_offset_seconds"];
        Test.assert(data.accept(0,OpenMeteo.current(sample["current"]),now));
        Test.assert(data.accept(1,OpenMeteo.series(sample["daily"],true,now),now));
        Test.assert(data.accept(2,OpenMeteo.series(sample["hourly"],false,now),now));
        data.persist();
        return key;
    }
}

(:test)
class MeteoClient extends WeatherClient {
    var lastPath = "";
    var params as Lang.Dictionary = {};
    var count = 0;

    function initialize() {
        WeatherClient.initialize();
    }

    function request(path, query) {
        ++count;
        lastPath = path;
        params = query;
    }

    function begin() {
        Settings.save(Source.CACHE, []);
        fixed = "40.71,-74.01";
        refresh(true, false);
    }
}

(:test)
function testFreeForecast(logger) {
    var now = Time.now().value();
    var client = new MeteoClient();
    client.begin();
    Test.assert(client.busy && !client.missingKey);
    Test.assertEqual(1, client.count);
    Test.assertEqual("https://api.open-meteo.com/v1/forecast", client.lastPath);
    Test.assertEqual("40.71", client.params["latitude"]);
    Test.assertEqual("-74.01", client.params["longitude"]);
    Test.assertEqual("auto", client.params["timezone"]);
    Test.assertEqual("unixtime", client.params["timeformat"]);
    Test.assertEqual("13", client.params["forecast_hours"]);
    Test.assertEqual("5", client.params["forecast_days"]);
    var fields = client.params["current"] as Lang.String;
    Test.assert(fields.find("pressure_msl") != null);
    Test.assert(fields.find("visibility") != null);
    Test.assert(fields.find("cloud_cover") != null);
    var headers = {};
    Test.assertEqual(client.lastPath, client.service.endpoint(client.lastPath, headers));
    Test.assertEqual(0, headers.size());
    client.refresh(true, false);
    Test.assertEqual(1, client.count);
    client.response(200, MeteoFixture.weather(now));
    var data = client.data;
    Test.assertEqual(2, client.count);
    Test.assertEqual("https://air-quality-api.open-meteo.com/v1/air-quality", client.lastPath);
    Test.assertEqual("us_aqi", client.params["current"]);
    Test.assertEqual(12, data.hours.size());
    Test.assertEqual(5, data.days.size());
    Test.assertEqual(0, data.today(now));
    Test.assertEqual(0, data.hours[0][Forecast.POP]);
    Test.assertEqual(70, data.hours[11][Forecast.POP]);
    Test.assertEqual("W", Forecast.compass(data.hours[0][Forecast.DIR]));
    Test.assertEqual(16, data.hours[0][Forecast.SPEED]);
    Test.assertEqual(95, data.days[0][Forecast.POP]);
    Test.assertEqual(-3, data.days[0][Forecast.TEMP]);
    Test.assertEqual(-9, data.days[0][Forecast.LOW]);
    Test.assertEqual(-18000, data.offset);
    var row = data.current as Lang.Array;
    Test.assertEqual(35, row[Forecast.ICON]);
    Test.assertEqual("Partly cloudy",row[Forecast.PHRASE]);
    Test.assertEqual(-11, row[Forecast.FEELS]);
    Test.assertEqual(93, row[Forecast.HUMIDITY]);
    Test.assertEqual(-6, row[Forecast.DEW]);
    Test.assertEqual(0, row[Forecast.UV]);
    Test.assertEqual(1013.25, row[Forecast.PRESSURE]);
    Test.assertEqual(16.5, row[Forecast.VISIBILITY]);
    Test.assertEqual(48, row[Forecast.CLOUD_COVER]);
    Test.assertEqual(10, Forecast.speed(row[Forecast.SPEED], false));
    client.response(200, MeteoFixture.air(now, 101));
    Test.assert(!client.busy && client.error.equals(""));
    Test.assertEqual(101, data.airIndex);
    return true;
}

(:test)
function testTimeZones(logger) {
    var data = new WeatherStore();
    // At 22:00 UTC on Monday, 2024-01-01, the first three offsets cross midnight.
    var utc = 1704146400;
    data.offset = 10800;
    Test.assertEqual(1, data.hourOf(utc));
    Test.assertEqual("Tue", Forecast.weekday(data.dayOf(utc)));
    data.offset = 25200;
    Test.assertEqual(5, data.hourOf(utc));
    data.offset = 36000;
    Test.assertEqual(8, data.hourOf(utc));
    data.offset = -18000;
    Test.assertEqual(17, data.hourOf(utc));
    Test.assertEqual("Mon", Forecast.weekday(data.dayOf(utc)));
    data.offset = 19800;
    Test.assertEqual(3, data.hourOf(utc));
    var now = Time.now().value();
    var weather = MeteoFixture.weather(now) as Lang.Dictionary;
    data.offset = -18000;
    Test.assert(data.accept(1, OpenMeteo.series(weather["daily"], true, now), now));
    Test.assert(data.accept(2, OpenMeteo.series(weather["hourly"], false, now), now));
    Test.assertEqual(0, data.today(now));
    Test.assertEqual(1, data.today(now+86400));
    Test.assertEqual(0, data.firstHour(now));
    var nextHour = data.hours[0][Forecast.EPOCH];
    Test.assertEqual(1, data.firstHour(nextHour));
    Test.assert(data.needs(2, nextHour));
    return true;
}

(:test)
function testNoGpsLookupOrKey(logger) {
    Settings.save(Source.CACHE, []);
    var client = new MeteoClient();
    client.busy = true;
    client.force = true;
    var position = new Position.Location({:latitude=>40.7128, :longitude=>-74.0060, :format=>:degrees});
    client.locate(position, Time.now().value());
    Test.assertEqual("40.71,-74.01", client.data.key);
    Test.assertEqual(1, client.count);
    Test.assertEqual("https://api.open-meteo.com/v1/forecast", client.lastPath);
    Test.assertEqual("40.71", client.params["latitude"]);
    client.stop();
    client.response(200, MeteoFixture.weather(Time.now().value()));
    Test.assert(!client.busy && client.data.current == null);
    var demo = new MeteoClient();
    demo.start(true);
    demo.refresh(true, true);
    Test.assert(demo.data.demo && !demo.busy);
    Test.assertEqual(0, demo.count);
    return true;
}

(:test)
function testFixedCoordinates(logger) {
    var client = new MeteoClient();
    var invalid = ["Seattle","0,","-,2","92,0","0,181","12.3.4,0","1,2,3"];
    for (var i = 0; i < invalid.size(); ++i) {
        client.fixed = invalid[i];
        client.refresh(true, false);
        Test.assert(!client.busy && client.error.equals("Check location"));
    }
    Test.assertEqual(0, client.count);
    client.fixed = "0,-74.006";
    client.refresh(true, false);
    Test.assertEqual("0.00", client.params["latitude"]);
    Test.assertEqual("-74.01", client.params["longitude"]);
    return true;
}

(:test)
function testWmoConditions(logger) {
    Test.assertEqual(1, OpenMeteo.icon(0, true));
    Test.assertEqual(33, OpenMeteo.icon(0, false));
    Test.assertEqual(3, OpenMeteo.icon(2, true));
    Test.assertEqual(38, OpenMeteo.icon(3, false));
    Test.assertEqual(11, OpenMeteo.icon(48, true));
    Test.assertEqual(26, OpenMeteo.icon(56, false));
    Test.assertEqual(18, OpenMeteo.icon(65, true));
    Test.assertEqual(22, OpenMeteo.icon(75, true));
    Test.assertEqual(43, OpenMeteo.icon(85, false));
    Test.assertEqual(41, OpenMeteo.icon(97, false));
    Test.assertEqual("Storm with hail", OpenMeteo.phrase(99));
    Test.assertEqual(0, OpenMeteo.icon(101, true));
    Test.assert(OpenMeteo.phrase(null) == null);
    return true;
}

(:test)
function testMeteoPartialArrays(logger) {
    Test.assert(OpenMeteo.current([]) == null);
    Test.assert(OpenMeteo.current({"time"=>1,"temperature_2m"=>null}) == null);
    Test.assert(OpenMeteo.series({}, true, 5) == null);
    Test.assert(OpenMeteo.series("missing", false, 5) == null);
    var table = {"time"=>[1000,2000,3000,4000,5000,5000,4000],
        "temperature_2m"=>[10,11,null,13,14,14,14],
        "wind_speed_10m"=>[0,-3,12,9],
        "precipitation_probability"=>[100,110,20,80,0]};
    var rows = OpenMeteo.series(table, false, 1000) as Lang.Array<Lang.Array>;
    Test.assertEqual(3, rows.size());
    Test.assertEqual(2000, rows[0][0]);
    Test.assert(rows[0][Forecast.SPEED] == null && rows[0][Forecast.POP] == null);
    Test.assertEqual(80, rows[1][Forecast.POP]);
    Test.assertEqual(0, rows[2][Forecast.POP]);
    Test.assert(rows[2][Forecast.SPEED] == null);
    Test.assertEqual(0, rows[2][Forecast.ICON]);
    Test.assert(OpenMeteo.series({"time"=>[1000], "temperature_2m_max"=>[2],
                "temperature_2m_min"=>[3]}, true, 1100) == null);
    return true;
}

(:test)
function testMeteoCacheAndRecovery(logger) {
    var now = Time.now().value();
    var client = new MeteoClient();
    client.begin();
    client.response(200, MeteoFixture.weather(now));
    client.response(200, MeteoFixture.air(now, 38));

    var restored = new WeatherStore();
    restored.selectLocation("40.71,-74.01", "New York", now+10);
    Test.assertEqual(12, restored.hours.size());
    Test.assertEqual(5, restored.days.size());
    Test.assertEqual(38, restored.airIndex);
    Test.assertEqual(1013.25, restored.detail(Forecast.PRESSURE));
    Test.assertEqual(16.5, restored.detail(Forecast.VISIBILITY));
    Test.assertEqual(48, restored.detail(Forecast.CLOUD_COVER));
    Test.assertEqual(-18000, restored.offset);
    Test.assertEqual(0, restored.today(now));
    Test.assert(!restored.needs(0, now+1199));
    Test.assert(restored.needs(0, now+1201));

    // Disconnect and invalid data must leave valid sections available.
    client.refresh(true, false);
    client.response(-101, null);
    Test.assert(!client.busy && client.error.equals("Check phone"));
    client.refresh(true, false);
    client.response(429, {});
    Test.assert(!client.busy && client.error.equals("API limit"));
    client.refresh(true, false);
    client.response(200, {"utc_offset_seconds"=>-18000, "hourly"=>{}, "current"=>null});
    Test.assert(!client.busy && client.error.equals("Missing data"));
    Test.assertEqual(12, client.data.hours.size());
    Test.assertEqual(5, client.data.days.size());
    Test.assertEqual(38, client.data.airIndex);
    Test.assert(client.data.current != null);

    restored.selectLocation("47.61,-122.33", "Seattle", now+10);
    Test.assert(restored.current == null && restored.airIndex == null && restored.offset == null);
    Test.assertEqual(0, restored.days.size());
    restored.selectLocation("40.71,-74.01", "New York", now+86500);
    Test.assert(restored.current == null && restored.airIndex == null && restored.hours.size() == 0);
    return true;
}

(:test)
function testFirstPaintUsesSavedForecast(logger) {
    var now = Time.now().value();
    var old = new MeteoClient();
    old.begin();
    old.response(200, MeteoFixture.weather(now));
    old.response(200, MeteoFixture.air(now, 65));
    PropertyStore.setSetting(Source.FIXED, old.fixed);
    var client = new MeteoClient();
    client.start(false);
    Test.assert(client.pending && !client.busy && !client.locating);
    Test.assertEqual(0, client.count);
    Test.assertEqual(-5.4, client.data.current[Forecast.TEMP]);
    Test.assertEqual(65, client.data.airIndex);
    Test.assertEqual(old.data.hours[0][Forecast.POP], client.data.hours[0][Forecast.POP]);
    Test.assertEqual(old.data.days[0][Forecast.TEMP], client.data.days[0][Forecast.TEMP]);
    Test.assertEqual(old.data.days[0][Forecast.LOW], client.data.days[0][Forecast.LOW]);
    var revision = weatherApp().revision;
    client.resume();
    client.resume();
    Test.assertEqual(12, client.data.hours.size());
    Test.assertEqual(5, client.data.days.size());
    Test.assert(!client.busy && !client.pending && client.count == 0);
    Test.assertEqual(revision, weatherApp().revision);
    PropertyStore.setSetting(Source.FIXED, "");
    return true;
}

(:test)
function testFirstFrameAndFastTurn(logger) {
    var now = Time.now().value();
    var key = MeteoFixture.saveForecast(now);
    var data = new WeatherStore();
    data.loadLocation(key, "Home", now, true);
    Test.assertEqual(1, data.hours.size());
    Test.assertEqual(1, data.days.size());
    Test.assertEqual(-5.4, data.current[Forecast.TEMP]);
    Test.assertEqual(-3, data.days[0][Forecast.TEMP]);
    Test.assertEqual(0, data.hours[0][Forecast.POP]);
    // START on Hourly may arrive before the first deferred GPS check.
    var app = weatherApp();
    var previous = app.client;
    app.client = new MeteoClient();
    app.client.data = data;
    var view = new WeatherView(true);
    Test.assert(view.turn(1));
    Test.assert(view.moreHours());
    Test.assertEqual(1, view.group);
    Test.assertEqual(12, data.hours.size());
    Test.assertEqual(5, data.days.size());
    Test.assertEqual(70, data.hours[11][Forecast.POP]);
    app.client = previous;
    return true;
}

(:test)
function testDeferredRowsRemainIsolated(logger) {
    var now = 1728043200;
    var key = MeteoFixture.saveForecast(now);
    var data = new WeatherStore();
    data.loadLocation(key, "", now+3601, true);
    Test.assertEqual(1, data.firstHour(now+3601));
    Test.assertEqual(2, data.hours.size());
    Test.assertEqual(10, data.hours[1][Forecast.POP]);
    data.persist();
    var cache = Settings.load(Source.CACHE) as Lang.Array;
    var days = cache[3] as Lang.Array;
    Test.assertEqual(5, days.size());
    days[3] = ["bad"];
    Settings.save(Source.CACHE,cache);
    data = new WeatherStore();
    data.loadLocation(key, "", now+1, true);
    data.completeForecast();
    data.completeForecast();
    Test.assertEqual(0, data.days.size());
    Test.assertEqual(0, data.stamps[1]);
    Test.assertEqual(12, data.hours.size());
    Test.assert(data.current != null);
    data = new WeatherStore();
    data.loadLocation(key, "", now+1, true);
    data.selectLocation("47.61,-122.33", "Away", now+1);
    data.completeForecast();
    Test.assert(data.current == null && data.hours.size() == 0 && data.days.size() == 0);
    // The local date crosses midnight before the watch's own date.
    var midnight = now-now%86400+86400+18000;
    key = MeteoFixture.saveForecast(midnight-1800);
    data = new WeatherStore();
    data.loadLocation(key, "", midnight+1, true);
    Test.assertEqual(1, data.today(midnight+1));
    Test.assertEqual(2, data.days.size());
    Test.assertEqual(0, data.days[1][Forecast.TEMP]);
    data.completeForecast();
    Test.assertEqual(5, data.days.size());
    return true;
}

(:test)
function testSavedLocationAndOfflineRefresh(logger) {
    var now = Time.now().value();
    var old = new MeteoClient();
    old.begin();
    old.response(200, MeteoFixture.weather(now));
    old.response(200, MeteoFixture.air(now, 65));
    old.data.stamps[0] = now-1201;
    old.data.current[Forecast.EPOCH] = now-1201;
    old.data.persist();
    var previous = Settings.load(Source.LOCATION);
    PropertyStore.setSetting(Source.FIXED, "");
    Settings.save(Source.LOCATION, [old.fixed, old.fixed, "Home", now-1201]);
    var client = new MeteoClient();
    client.start(false);
    Test.assert(client.pending && !client.busy && !client.locating);
    Test.assertEqual(0, client.count);
    Test.assertEqual("Home", client.data.place);
    Test.assertEqual(-5.4, client.data.current[Forecast.TEMP]);
    client.stop();
    Settings.save(Source.LOCATION, previous);

    // Stay offline with a fixed location so the simulator's GPS cannot
    // switch to a different city while the deferred refresh is running.
    PropertyStore.setSetting(Source.FIXED, old.fixed);
    client = new MeteoClient();
    client.start(false);
    Test.assert(client.pending && client.count == 0);
    Test.assertEqual(-5.4, client.data.current[Forecast.TEMP]);
    client.resume();
    Test.assert(client.busy && client.count == 1);
    client.response(-101, null);
    Test.assert(!client.busy && !client.pending);
    Test.assertEqual("Check phone", client.error);
    Test.assertEqual(-5.4, client.data.current[Forecast.TEMP]);
    Test.assertEqual(12, client.data.hours.size());
    Test.assertEqual(5, client.data.days.size());
    Test.assertEqual(65, client.data.airIndex);
    PropertyStore.setSetting(Source.FIXED, "");
    return true;
}

(:test)
function testDeferredRefreshLifecycle(logger) {
    // No request until the first paint, even when there is no cache.
    Settings.save(Source.CACHE, []);
    PropertyStore.setSetting(Source.FIXED, "40.71,-74.01");
    var client = new MeteoClient();
    client.start(false);
    Test.assert(client.pending && client.data.current == null);
    Test.assertEqual(0, client.count);
    client.afterPaint();
    client.afterPaint();
    client.stop();
    client.resume();
    Test.assert(!client.pending && !client.busy && client.count == 0);

    client = new MeteoClient();
    client.start(false);
    client.resume();
    client.resume();
    Test.assert(client.busy && client.count == 1 && !client.pending);
    client.stop();

    // A manual refresh supersedes the queued check, including its location.
    client = new MeteoClient();
    client.start(false);
    client.afterPaint();
    client.fixed = "48.86,2.35";
    client.refresh(true, false);
    client.resume();
    Test.assert(client.busy && client.force && !client.pending);
    Test.assertEqual("2.35", client.params["longitude"]);
    Test.assertEqual(1, client.count);
    client.stop();
    PropertyStore.setSetting(Source.FIXED, "");
    return true;
}

(:test)
function testReopenAndMove(logger) {
    var now = Time.now().value();
    var client = new MeteoClient();
    client.begin();
    client.response(200, MeteoFixture.weather(now));
    client.response(200, MeteoFixture.air(now, 65));
    // A recent forecast can be opened while offline, with no HTTP request.
    var reopened = new MeteoClient();
    reopened.fixed = client.fixed;
    reopened.refresh(false, false);
    Test.assert(!reopened.busy && reopened.count == 0);
    Test.assertEqual(12, reopened.data.hours.size());
    Test.assertEqual(65, reopened.data.airIndex);
    // A different place must not inherit the old city's forecast or AQI.
    reopened.fixed = "48.86,2.35";
    reopened.refresh(false, false);
    Test.assert(reopened.busy && reopened.count == 1);
    Test.assertEqual("2.35", reopened.params["longitude"]);
    Test.assert(reopened.data.current == null && reopened.data.airIndex == null);
    reopened.response(-101, null);
    Test.assert(reopened.data.current == null && !reopened.busy);
    return true;
}

(:test)
function testAirQualityIsOptional(logger) {
    var now = Time.now().value();
    var client = new MeteoClient();
    client.begin();
    client.response(200, MeteoFixture.weather(now));
    client.response(503, null);
    Test.assert(client.data.airIndex == null);
    Test.assert(!client.busy && client.error.equals(""));
    Test.assertEqual(1013.25, client.data.detail(Forecast.PRESSURE));
    Test.assertEqual(12, client.data.hours.size());
    Test.assertEqual(5, client.data.days.size());
    var fresh = new WeatherStore();
    fresh.selectLocation(client.data.key, "", now+10);
    Test.assertEqual(12, fresh.hours.size());
    Test.assert(fresh.current != null);
    client.refresh(true, false);
    client.response(200, MeteoFixture.weather(now));
    client.response(200, MeteoFixture.air(now-7500, 325));
    Test.assert(client.data.airIndex == null);
    Test.assertEqual("Good", Forecast.airLabel(50));
    Test.assertEqual("Moderate", Forecast.airLabel(51));
    Test.assertEqual("Sensitive groups", Forecast.airLabel(104));
    Test.assertEqual("Unhealthy", Forecast.airLabel(155));
    Test.assertEqual("Very unhealthy", Forecast.airLabel(250));
    Test.assertEqual("Hazardous", Forecast.airLabel(301));
    return true;
}

(:test)
function testIncompleteConditions(logger) {
    var now = Time.now().value();
    var row = OpenMeteo.current({"time"=>now, "temperature_2m"=>0,
        "pressure_msl"=>0, "visibility"=>-1, "cloud_cover"=>101,
        "relative_humidity_2m"=>120, "wind_speed_10m"=>-5, "uv_index"=>-1}) as Lang.Array;
    Test.assertEqual(0, row[Forecast.TEMP]);
    Test.assertEqual(0, row[Forecast.ICON]);
    Test.assert(row[Forecast.PHRASE] == null && row[Forecast.HUMIDITY] == null);
    Test.assert(row[Forecast.SPEED] == null && row[Forecast.UV] == null);
    Test.assert(row[Forecast.PRESSURE] == null && row[Forecast.VISIBILITY] == null);
    Test.assert(row[Forecast.CLOUD_COVER] == null);
    var clear = OpenMeteo.current({"time"=>now, "temperature_2m"=>0,
        "visibility"=>0, "cloud_cover"=>0}) as Lang.Array;
    Test.assert(clear[Forecast.PRESSURE] == null);
    Test.assertEqual(0.0, clear[Forecast.VISIBILITY]);
    Test.assertEqual(0, clear[Forecast.CLOUD_COVER]);
    var data = new WeatherStore();
    Test.assert(data.accept(0, row, now));
    Test.assert(!data.accept(0, row, now+86400));
    Test.assert(!data.accept(0, row, now-3601));
    Test.assert(!data.accept(2, [[1,2]], now));
    return true;
}
