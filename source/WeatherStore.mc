import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Each response replaces only its own section, and only after validation.
// The location key and data are written together, never as separate values.
class WeatherStore {
    var place = "";
    var key = "";
    var current as Lang.Array? = null;
    var hours as Lang.Array<Lang.Array> = [];
    var days as Lang.Array<Lang.Array> = [];
    var stamps as Lang.Array = [0, 0, 0];
    var demo = false;
    var metric = true;
    var clock24 = true;

    function initialize() {
        metric = Settings.metric();
        clock24 = Toybox.System.getDeviceSettings().is24Hour;
    }

    function selectLocation(newKey, name, now) {
        if (!key.equals(newKey)) {
            key = newKey;
            current = null;
            hours = [];
            days = [];
            stamps = [0, 0, 0];
            var stored = Settings.load("forecast-v1");
            if (stored instanceof Lang.Array && stored.size() == 5 && newKey.equals(stored[0])) {
                var times = stored[1];
                if (times instanceof Lang.Array && times.size() == 3) {
                    for (var i = 0; i < 3; ++i) {
                        var t = times[i];
                        if (t instanceof Lang.Number && t <= now && t > now-86400) {
                            if (accept(i, stored[i+2], t) && i == 0 && now-current[0] >= 86400) {
                                current = null;
                                stamps[0] = 0;
                            }
                        }
                    }
                }
            }
        }
        place = name;
    }

    // Cache entries can survive upgrades. Validate their shape before use.
    private function valid(row, section) {
        var width = section == 0 ? 10 : (section == 1 ? 7 : 6);
        if (!(row instanceof Lang.Array) || row.size() != width ||
            !(row[0] instanceof Lang.Number) || !(row[1] instanceof Lang.Number) ||
            Forecast.number(row[2]) == null) { return false; }
        var fields = section == 2 ? width : width-1;
        for (var j = 3; j < fields; ++j) {
            if (row[j] != null && Forecast.number(row[j]) == null) { return false; }
        }
        if (fields < width && row[fields] != null && !(row[fields] instanceof Lang.String)) {
            return false;
        }
        return section != 1 || (row[Forecast.LOW] != null && row[Forecast.NIGHT] != null);
    }

    function accept(section, rows, stamp) {
        if (!(rows instanceof Lang.Array) || rows.size() == 0) { return false; }
        if (section == 0) {
            if (!valid(rows, 0) || stamp-rows[0] >= 86400 || rows[0]-stamp > 3600) { return false; }
            current = rows;
        } else {
            if (rows.size() > (section == 1 ? 5 : 12)) { return false; }
            for (var i = 0; i < rows.size(); ++i) {
                if (!valid(rows[i], section)) { return false; }
            }
            if (section == 1) { days = rows; } else { hours = rows; }
        }
        stamps[section] = stamp;
        return true;
    }

    function persist() {
        if (!demo && key.length() > 0) {
            Settings.save("forecast-v1", [key, stamps, current, days, hours]);
        }
    }

    function needs(section, now) {
        var ttl = [1200, 10800, 3600][section];
        var elapsed = now - stamps[section];
        if (stamps[section] == 0 || elapsed < 0 || elapsed >= ttl) { return true; }
        // Refresh daily highs on the first opening after midnight.
        return section == 1 && dayOf(stamps[section]) != dayOf(now);
    }

    function dayOf(epoch) {
        return Gregorian.info(new Time.Moment(epoch), Time.FORMAT_SHORT).day_of_week;
    }

    function firstHour(now) {
        var i = 0;
        while (i < hours.size() && hours[i][Forecast.EPOCH] + 3600 <= now) { ++i; }
        return i;
    }

    function displayTime() {
        return demo ? stamps[0] : Time.now().value();
    }

    // AccuWeather normally returns today followed by four future days.
    // Do not present yesterday's high as today's when viewing cached data.
    function today(now) {
        var weekday = dayOf(now);
        for (var i = 0; i < days.size(); ++i) {
            if (dayOf(days[i][Forecast.EPOCH]) == weekday) { return i; }
        }
        return -1;
    }

    function preview(now) {
        demo = true;
        place = "Demo";
        key = "";
        current = [now, 3, 23, 24, 16, 225, 63, 16, 3, "Partly sunny"];
        stamps = [now, now, now];
        hours = [];
        days = [];
        var icons = [1, 1, 3, 3, 12, 15, 12, 7, 6, 35, 34, 33];
        var temps = [24, 25, 26, 26, 24, 22, 21, 21, 20, 19, 18, 17];
        var pop = [5, 5, 10, 25, 55, 80, 65, 30, 20, 10, 5, 5];
        var base = now - now % 3600;
        for (var i = 0; i < 12; ++i) {
            hours.add([base+(i+1)*3600, icons[i], temps[i], pop[i], 16+i, 225+(i/4)*45]);
        }
        var today = Time.today().value() + 43200;
        days = [[today, 3, 26, 80, 16, 35, "Good"], [today+86400, 4, 25, 10, 15, 33, null],
            [today+172800, 15, 22, 60, 14, 40, null], [today+259200, 12, 19, 45, 12, 38, null],
            [today+345600, 1, 24, 5, 13, 33, null]];
    }
}
