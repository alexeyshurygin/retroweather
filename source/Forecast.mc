import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;

// Keep the object store small. The first three slots are shared by every row.
// All temperatures are Celsius, all speeds km/h. Convert only when drawing.
module Forecast {
    const EPOCH = 0;
    const ICON = 1;
    const TEMP = 2;
    const POP = 3;      // Hourly or daily probability of precipitation
    const SPEED = 4;
    const DIR = 5;      // Wind source in degrees clockwise from north
    const LOW = 4;      // Daily only
    const NIGHT = 5;    // Night icon for compact daily forecasts
    const AIR = 6;      // Optional daily air quality category
    const FEELS = 3;    // Current conditions only
    const HUMIDITY = 6;
    const DEW = 7;
    const UV = 8;
    const PHRASE = 9;

    function number(value) {
        return (value instanceof Lang.Number || value instanceof Lang.Float ||
                value instanceof Lang.Double || value instanceof Lang.Long) ? value : null;
    }

    function bounded(value, lo, hi) {
        var n = number(value);
        return (n != null && n >= lo && n <= hi) ? n : null;
    }

    function field(obj, key) {
        return (obj instanceof Lang.Dictionary) ? obj[key] : null;
    }

    // Current conditions include Metric/Imperial pairs. Forecasts return
    // a single measurement in the units selected in the request.
    function measure(obj, maxValue) {
        var metric = field(obj, "Metric");
        if (metric != null) { obj = metric; }
        var val = number(field(obj, "Value"));
        if (val == null) { return null; }
        var unit = field(obj, "Unit");
        if (unit != null && unit.equals("F")) { val = (val - 32) / 1.8; }
        if (unit != null && (unit.equals("mi/h") || unit.equals("mph"))) {
            val *= 1.609344;
        }
        return bounded(val, -150, maxValue);
    }

    function windSpeed(row) {
        return bounded(measure(field(field(row, "Wind"), "Speed"), 500), 0, 500);
    }

    function windDir(row) {
        return bounded(field(field(field(row, "Wind"), "Direction"), "Degrees"), 0, 360);
    }

    function icon(value) {
        var i = bounded(value, 1, 44);
        return i == null ? 0 : i.toNumber();
    }

    function current(data) {
        if (!(data instanceof Lang.Array) || data.size() == 0) { return null; }
        var row = data[0];
        if (!(row instanceof Lang.Dictionary)) { return null; }
        var epoch = bounded(field(row, "EpochTime"), 1, 2147483647);
        var c = measure(field(row, "Temperature"), 100);
        if (epoch == null || c == null) { return null; }
        var phrase = row["WeatherText"];
        return [epoch.toNumber(), icon(row["WeatherIcon"]), c,
            measure(row["RealFeelTemperature"], 120), windSpeed(row), windDir(row),
            bounded(row["RelativeHumidity"], 0, 100), measure(row["DewPoint"], 100),
            bounded(row["UVIndex"], 0, 50), phrase instanceof Lang.String ? phrase : null];
    }

    // Only use the provider's percentages. HasPrecipitation is not a probability.
    function hours(data) {
        if (!(data instanceof Lang.Array)) { return null; }
        var rows = [];
        var previous = 0;
        for (var i = 0; i < data.size() && rows.size() < 12; ++i) {
            var row = data[i];
            if (!(row instanceof Lang.Dictionary)) { continue; }
            var epoch = bounded(field(row, "EpochDateTime"), 1, 2147483647);
            var c = measure(field(row, "Temperature"), 100);
            if (epoch == null || epoch <= previous || c == null) { continue; }
            previous = epoch.toNumber();
            rows.add([previous, icon(row["WeatherIcon"]), c,
                bounded(row["PrecipitationProbability"], 0, 100), windSpeed(row), windDir(row)]);
        }
        return rows.size() > 0 ? rows : null;
    }

    function airQuality(list) {
        if (!(list instanceof Lang.Array)) { return null; }
        for (var i = 0; i < list.size(); ++i) {
            var name = field(list[i], "Name");
            var category = field(list[i], "Category");
            if (("AirQuality".equals(name) || "Air Quality".equals(name)) &&
                category instanceof Lang.String && category.length() > 0) { return category; }
        }
        return null;
    }

    function days(data) {
        var list = field(data, "DailyForecasts");
        if (!(list instanceof Lang.Array)) { return null; }
        var rows = [];
        var previous = 0;
        for (var i = 0; i < list.size() && rows.size() < 5; ++i) {
            var row = list[i];
            if (!(row instanceof Lang.Dictionary)) { continue; }
            var epoch = bounded(field(row, "EpochDate"), 1, 2147483647);
            var temp = field(row, "Temperature");
            var hi = measure(field(temp, "Maximum"), 100);
            var lo = measure(field(temp, "Minimum"), 100);
            if (epoch == null || epoch <= previous || hi == null || lo == null) { continue; }
            var day = row["Day"];
            previous = epoch.toNumber();
            rows.add([previous, icon(field(day, "Icon")), hi,
                bounded(field(day, "PrecipitationProbability"), 0, 100), lo,
                icon(field(row["Night"], "Icon")), airQuality(row["AirAndPollen"])]);
        }
        return rows.size() > 0 ? rows : null;
    }

    function round(n) {
        return Math.round(n).toNumber();
    }

    function temperature(c, metric) {
        if (c == null) { return null; }
        return round(metric ? c : c * 1.8 + 32);
    }

    function speed(kph, metric) {
        if (kph == null) { return null; }
        return round(metric ? kph : kph / 1.609344);
    }

    function compass(degrees) {
        if (degrees == null) { return ""; }
        return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][round(degrees/45.0) % 8];
    }

    function hourLabel(hour, use24) {
        if (use24) { return hour.format("%02d"); }
        return ((hour + 11) % 12 + 1).toString() + (hour < 12 ? "a" : "p");
    }

    function weekday(day) {
        return ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"][day - 1];
    }

    function ageLabel(seconds) {
        if (seconds < 60) { return "Now"; }
        if (seconds < 3600) { return (seconds / 60).toString() + "m ago"; }
        return (seconds / 3600).toString() + "h ago";
    }
}
