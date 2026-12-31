import Toybox.Lang;

// Open-Meteo uses WMO condition codes and parallel arrays. Convert them
// directly into the compact rows shared by the watch pages.
module OpenMeteo {
    function icon(code, daylight) {
        if (code == 0) { return daylight ? 1 : 33; }
        if (code == 1) { return daylight ? 2 : 34; }
        if (code == 2) { return daylight ? 3 : 35; }
        if (code == 3) { return daylight ? 7 : 38; }
        if (code == 45 || code == 48) { return daylight ? 11 : 37; }
        if (code == 51 || code == 53 || code == 55) { return daylight ? 12 : 39; }
        if (code == 56 || code == 57 || code == 66 || code == 67) { return 26; }
        if (code == 61 || code == 63 || code == 65) { return daylight ? 18 : 40; }
        if (code == 71 || code == 73 || code == 75 || code == 77) { return daylight ? 22 : 44; }
        if (code == 80 || code == 81 || code == 82) { return daylight ? 12 : 39; }
        if (code == 85 || code == 86) { return daylight ? 19 : 43; }
        if (code == 95 || code == 96 || code == 97 || code == 99) { return daylight ? 15 : 41; }
        return 0;
    }

    function phrase(code) {
        if (Forecast.number(code) == null) { return null; }
        switch (code.toNumber()) {
            case 0: return "Clear";
            case 1: return "Mainly clear";
            case 2: return "Partly cloudy";
            case 3: return "Overcast";
            case 45: case 48: return "Fog";
            case 51: case 53: case 55: return "Drizzle";
            case 56: case 57: return "Freezing drizzle";
            case 61: case 63: return "Rain";
            case 65: return "Heavy rain";
            case 66: case 67: return "Freezing rain";
            case 71: case 73: case 77: return "Snow";
            case 75: return "Heavy snow";
            case 80: case 81: case 82: return "Showers";
            case 85: case 86: return "Snow showers";
            case 95: case 97: return "Thunderstorm";
            case 96: case 99: return "Storm with hail";
        }
        return null;
    }

    function current(row) {
        if (!(row instanceof Lang.Dictionary)) { return null; }
        var epoch = Forecast.bounded(row["time"], 1, 2147483647);
        var c = Forecast.bounded(row["temperature_2m"], -150, 100);
        if (epoch == null || c == null) { return null; }
        var code = Forecast.number(row["weather_code"]);
        var meters = Forecast.bounded(row["visibility"], 0, 1000000);
        return [epoch.toNumber(), icon(code, row["is_day"] != 0), c,
            Forecast.bounded(row["apparent_temperature"], -150, 120),
            Forecast.bounded(row["wind_speed_10m"], 0, 500),
            Forecast.bounded(row["wind_direction_10m"], 0, 360),
            Forecast.bounded(row["relative_humidity_2m"], 0, 100),
            Forecast.bounded(row["dew_point_2m"], -150, 100),
            Forecast.bounded(row["uv_index"], 0, 50), phrase(code),
            Forecast.bounded(row["pressure_msl"], 800, 1100),
            meters == null ? null : meters / 1000.0,
            Forecast.bounded(row["cloud_cover"], 0, 100)];
    }

    // Missing fields in one vector must not shift the times of other fields.
    function at(vector, i) {
        return vector instanceof Lang.Array && vector.size() > i ? Forecast.number(vector[i]) : null;
    }

    function series(table, daily, now) {
        if (!(table instanceof Lang.Dictionary)) { return null; }
        var times = table["time"];
        if (!(times instanceof Lang.Array)) { return null; }
        var codes = table["weather_code"];
        var highs = table[daily ? "temperature_2m_max" : "temperature_2m"];
        var pop = table[daily ? "precipitation_probability_max" : "precipitation_probability"];
        var limit = daily ? 5 : 12;
        var rows = [];
        var previous = 0;
        for (var i = 0; i < times.size() && rows.size() < limit && i < limit+1; ++i) {
            var epoch = Forecast.bounded(times[i], 1, 2147483647);
            var temp = Forecast.bounded(at(highs, i), -150, 100);
            if (epoch == null || epoch <= previous || temp == null) { continue; }
            // Each hourly probability covers the hour ending at its timestamp.
            if (daily ? epoch+86400 <= now : epoch <= now) { continue; }
            var symbol = icon(at(codes, i), daily || at(table["is_day"], i) != 0);
            var chance = Forecast.bounded(at(pop, i), 0, 100);
            if (daily) {
                var low = Forecast.bounded(at(table["temperature_2m_min"], i), -150, 100);
                if (low == null || low > temp) { continue; }
                // Open-Meteo reports the maximum hourly probability for the day.
                rows.add([epoch.toNumber(), symbol, temp, chance, low, 0, null]);
            } else {
                rows.add([epoch.toNumber(), symbol, temp, chance,
                    Forecast.bounded(at(table["wind_speed_10m"], i), 0, 500),
                    Forecast.bounded(at(table["wind_direction_10m"], i), 0, 360)]);
            }
            previous = epoch.toNumber();
        }
        return rows.size() > 0 ? rows : null;
    }
}
