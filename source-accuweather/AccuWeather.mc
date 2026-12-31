import Toybox.Lang;

// Convert the provider's nested metric and imperial records to watch rows.
module AccuWeather {
    // Current conditions include Metric/Imperial pairs. Forecasts return
    // a single measurement in the units selected in the request.
    function measure(obj, maxValue) {
        var metric = Forecast.field(obj, "Metric");
        if (metric != null) { obj = metric; }
        var val = Forecast.number(Forecast.field(obj, "Value"));
        if (val == null) { return null; }
        var unit = Forecast.field(obj, "Unit");
        if (unit != null && unit.equals("F")) { val = (val - 32) / 1.8; }
        if (unit != null && (unit.equals("mi/h") || unit.equals("mph"))) {
            val *= 1.609344;
        }
        return Forecast.bounded(val, -150, maxValue);
    }

    function windSpeed(row) {
        return Forecast.bounded(measure(Forecast.field(Forecast.field(row, "Wind"), "Speed"), 500), 0, 500);
    }

    function windDir(row) {
        return Forecast.bounded(Forecast.field(Forecast.field(Forecast.field(row, "Wind"), "Direction"), "Degrees"), 0, 360);
    }

    function icon(value) {
        var i = Forecast.bounded(value, 1, 44);
        return i == null ? 0 : i.toNumber();
    }

    function current(data) {
        if (!(data instanceof Lang.Array) || data.size() == 0) { return null; }
        var row = data[0];
        if (!(row instanceof Lang.Dictionary)) { return null; }
        var epoch = Forecast.bounded(Forecast.field(row, "EpochTime"), 1, 2147483647);
        var c = measure(Forecast.field(row, "Temperature"), 100);
        if (epoch == null || c == null) { return null; }
        var phrase = row["WeatherText"];
        return [epoch.toNumber(), icon(row["WeatherIcon"]), c,
            measure(row["RealFeelTemperature"], 120), windSpeed(row), windDir(row),
            Forecast.bounded(row["RelativeHumidity"], 0, 100), measure(row["DewPoint"], 100),
            Forecast.bounded(row["UVIndex"], 0, 50), phrase instanceof Lang.String ? phrase : null,
            Forecast.bounded(measure(row["Pressure"], 1100), 300, 1100),
            Forecast.bounded(measure(row["Visibility"], 1000), 0, 1000),
            Forecast.bounded(row["CloudCover"], 0, 100)];
    }

    // Only use the provider's percentages. HasPrecipitation is not a probability.
    function hours(data) {
        if (!(data instanceof Lang.Array)) { return null; }
        var rows = [];
        var previous = 0;
        for (var i = 0; i < data.size() && rows.size() < 12; ++i) {
            var row = data[i];
            if (!(row instanceof Lang.Dictionary)) { continue; }
            var epoch = Forecast.bounded(Forecast.field(row, "EpochDateTime"), 1, 2147483647);
            var c = measure(Forecast.field(row, "Temperature"), 100);
            if (epoch == null || epoch <= previous || c == null) { continue; }
            previous = epoch.toNumber();
            rows.add([previous, icon(row["WeatherIcon"]), c,
                Forecast.bounded(row["PrecipitationProbability"], 0, 100), windSpeed(row), windDir(row)]);
        }
        return rows.size() > 0 ? rows : null;
    }

    function airQuality(list) {
        if (!(list instanceof Lang.Array)) { return null; }
        for (var i = 0; i < list.size(); ++i) {
            var name = Forecast.field(list[i], "Name");
            var category = Forecast.field(list[i], "Category");
            if (("AirQuality".equals(name) || "Air Quality".equals(name)) &&
                category instanceof Lang.String && category.length() > 0) { return category; }
        }
        return null;
    }

    function days(data) {
        var list = Forecast.field(data, "DailyForecasts");
        if (!(list instanceof Lang.Array)) { return null; }
        var rows = [];
        var previous = 0;
        for (var i = 0; i < list.size() && rows.size() < 5; ++i) {
            var row = list[i];
            if (!(row instanceof Lang.Dictionary)) { continue; }
            var epoch = Forecast.bounded(Forecast.field(row, "EpochDate"), 1, 2147483647);
            var temp = Forecast.field(row, "Temperature");
            var hi = measure(Forecast.field(temp, "Maximum"), 100);
            var lo = measure(Forecast.field(temp, "Minimum"), 100);
            if (epoch == null || epoch <= previous || hi == null || lo == null) { continue; }
            var day = row["Day"];
            previous = epoch.toNumber();
            rows.add([previous, icon(Forecast.field(day, "Icon")), hi,
                Forecast.bounded(Forecast.field(day, "PrecipitationProbability"), 0, 100), lo,
                icon(Forecast.field(row["Night"], "Icon")), airQuality(row["AirAndPollen"])]);
        }
        return rows.size() > 0 ? rows : null;
    }
}
