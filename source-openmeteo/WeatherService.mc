import Toybox.Lang;
import Toybox.Time;

// A compact forecast supplies all three sections. The optional CAMS request
// runs only after the weather is on screen and never invalidates a forecast.
class WeatherService {
    const WEATHER = "https://api.open-meteo.com/v1/forecast";
    const AIR = "https://air-quality-api.open-meteo.com/v1/air-quality";
    private var _air = false;

    function configure() { return true; }
    function endpoint(url, headers) { return url; }
    function resolve(client, q) { client.resolved(q, ""); }

    private function coordinate(text, limit) {
        var digits = 0;
        var point = false;
        for (var i = 0; i < text.length(); ++i) {
            var ch = text.substring(i, i+1);
            if (i == 0 && ch.equals("-")) { continue; }
            if (ch.equals(".") && !point) { point = true; continue; }
            if ("0123456789".find(ch) == null) { return null; }
            ++digits;
        }
        if (digits == 0) { return null; }
        var n = text.toFloat();
        return n != null && n.abs() <= limit ? n.format("%.2f") : null;
    }

    function begin(client) {
        var data = client.data;
        var now = Time.now().value();
        if (!client.force && !data.needs(0, now) && !data.needs(1, now) && !data.needs(2, now)) {
            client.finish("");
            return;
        }
        _air = false;
        client.status = "Updating";
        send(client);
    }

    private function send(client) {
        var key = client.data.key;
        var comma = key.find(",");
        if (comma == null) { client.finish("Check location"); return; }
        var lat = coordinate(key.substring(0, comma), 90);
        var lon = coordinate(key.substring(comma+1, key.length()), 180);
        if (lat == null || lon == null) { client.finish("Check location"); return; }
        var params = {"latitude"=>lat, "longitude"=>lon, "timezone"=>"auto", "timeformat"=>"unixtime"};
        if (_air) {
            params["current"] = "us_aqi";
            client.request(AIR, params);
        } else {
            params["current"] = "temperature_2m,apparent_temperature,weather_code,relative_humidity_2m,dew_point_2m,uv_index,wind_speed_10m,wind_direction_10m,is_day,pressure_msl,visibility,cloud_cover";
            params["hourly"] = "temperature_2m,weather_code,precipitation_probability,wind_speed_10m,wind_direction_10m,is_day";
            params["daily"] = "temperature_2m_max,temperature_2m_min,weather_code,precipitation_probability_max";
            // The first slot is normally the hour already in progress.
            params["forecast_hours"] = "13";
            params["forecast_days"] = "5";
            client.request(WEATHER, params);
        }
    }

    function response(client, code, body) {
        var data = client.data;
        var now = Time.now().value();
        var current = Forecast.field(body, "current");
        if (_air) {
            if (code == 200 && current instanceof Lang.Dictionary) {
                var value = Forecast.bounded(current["us_aqi"], 0, 1000);
                var stamp = Forecast.bounded(current["time"], 1, 2147483647);
                if (value != null && stamp != null && stamp <= now+900 && stamp > now-7200) {
                    data.airIndex = Forecast.round(value);
                    data.airTime = stamp.toNumber();
                    data.persist();
                }
            }
            client.finish(client.error);
            return;
        }
        if (code != 200) { client.finish(client.errorText(code)); return; }
        if (!(body instanceof Lang.Dictionary)) { client.finish("Missing data"); return; }
        var offset = Forecast.bounded(body["utc_offset_seconds"], -43200, 50400);
        if (offset == null) { client.finish("Missing data"); return; }
        var valid = data.accept(0, OpenMeteo.current(current), now);
        var daily = data.accept(1, OpenMeteo.series(body["daily"], true, now), now);
        var hourly = data.accept(2, OpenMeteo.series(body["hourly"], false, now), now);
        if (!valid && !daily && !hourly) { client.finish("Missing data"); return; }
        if (!valid || !daily || !hourly) { client.error = "Missing data"; }
        data.offset = offset.toNumber();
        data.persist();
        if (valid && (client.force || now-data.airTime >= 3600)) {
            _air = true;
            client.status = "";
            send(client);
        } else {
            client.finish(client.error);
        }
    }
}
