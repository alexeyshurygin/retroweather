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
    var pressureUnit = Forecast.MMHG;
    var clock24 = true;
    var touch = false;
    var interactive = false;
    var offset = null;
    var airIndex = null;
    var airTime = 0;
    private var _remaining as Lang.Array?;

    function initialize() {
        var device = Toybox.System.getDeviceSettings();
        metric = Settings.metric(device);
        var unit = Settings.read("pressureUnit");
        if (unit == Forecast.HPA || unit == Forecast.INHG) { pressureUnit = unit; }
        clock24 = device.is24Hour;
        touch = device.isTouchScreen;
        interactive = device.screenWidth >= 400;
    }

    function selectLocation(newKey, name, now) {
        loadLocation(newKey, name, now, false);
    }

    function loadLocation(newKey, name, now, overview) {
        if (!key.equals(newKey)) {
            key = newKey;
            _remaining = null;
            current = null;
            hours = [];
            days = [];
            stamps = [0, 0, 0];
            offset = null;
            airIndex = null;
            airTime = 0;
            var stored = Settings.load(Source.CACHE);
            if (stored instanceof Lang.Array && (stored.size() == 5 || stored.size() == 8) && newKey.equals(stored[0])) {
                if (stored.size() == 8) {
                    if (stored[5] instanceof Lang.Number) {
                        offset = Forecast.bounded(stored[5], -43200, 50400);
                    }
                    if (stored[6] instanceof Lang.Number && stored[7] instanceof Lang.Number &&
                        stored[7] <= now+900 && stored[7] > now-7200) {
                        airIndex = Forecast.bounded(stored[6], 0, 1000);
                        airTime = stored[7];
                    }
                }
                var times = stored[1];
                if (times instanceof Lang.Array && times.size() == 3) {
                    for (var i = 0; i < 3; ++i) {
                        var t = times[i];
                        if (t instanceof Lang.Number && t <= now && t > now-86400) {
                            var rows = stored[i+2];
                            if (overview && i != 0 && current != null && offset != null &&
                                overviewRows(i, rows, now)) {
                                // The saved current hour and day cover everything Now
                                // needs. No second storage read or new cache format.
                                if (_remaining == null) { _remaining = new [2]; }
                                _remaining[i-1] = rows;
                                stamps[i] = t;
                            } else if (accept(i, rows, t) && i == 0 && now-current[0] >= 86400) {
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

    // Keep original indices, but stop at the first row Now can use even
    // after an hour or midnight rollover. A turn validates the rest.
    private function overviewRows(section, rows, now) {
        if (!(rows instanceof Lang.Array) || rows.size() < 2 ||
            rows.size() > (section == 1 ? 5 : 12)) { return false; }
        var prefix = [];
        var today = section == 1 ? dayOf(now) : null;
        for (var i = 0; i < rows.size(); ++i) {
            var row = rows[i];
            if (!valid(row, section)) { return false; }
            prefix.add(row);
            var epoch = (row as Lang.Array)[0];
            if (section == 1 ? dayOf(epoch) == today : epoch > now) { break; }
        }
        if (section == 1) { days = prefix; }
        else { hours = prefix; }
        return true;
    }

    // Only validated rows are exposed, including on a fast button press
    // before the post-draw refresh runs. Discard a malformed section alone.
    function completeForecast() {
        if (_remaining == null) { return; }
        for (var i = 1; i <= 2; ++i) {
            var rows = _remaining[i-1];
            if (rows != null && !accept(i, rows, stamps[i])) {
                if (i == 1) { days = []; }
                else { hours = []; }
                stamps[i] = 0;
            }
        }
        _remaining = null;
    }

    // Cache entries can survive upgrades. Validate their shape before use.
    private function valid(row, section) {
        if (!(row instanceof Lang.Array)) { return false; }
        var width = section == 0 ? Forecast.CURRENT_SIZE : (section == 1 ? 7 : 6);
        if ((row.size() != width && !(section == 0 && row.size() == 10)) ||
            !(row[0] instanceof Lang.Number) || !(row[1] instanceof Lang.Number) ||
            Forecast.number(row[2]) == null) { return false; }
        var text = section == 0 ? Forecast.PHRASE : (section == 1 ? Forecast.AIR : -1);
        var size = row.size();
        for (var j = 3; j < size; ++j) {
            var field = row[j];
            if (field == null) { continue; }
            if (j == text) {
                if (!(field instanceof Lang.String)) { return false; }
            } else if (!(field instanceof Lang.Number) && !(field instanceof Lang.Float) &&
                       !(field instanceof Lang.Double) && !(field instanceof Lang.Long)) { return false; }
        }
        return section != 1 || (row[Forecast.LOW] != null && row[Forecast.NIGHT] != null);
    }

    // Older installations may only have the first ten current fields offline.
    function detail(index) {
        return current != null && index < current.size() ? current[index] : null;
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
            completeForecast();
            Settings.save(Source.CACHE, [key, stamps, current, days, hours, offset, airIndex, airTime]);
        }
    }

    function needs(section, now) {
        if (section == 0 && current != null && current.size() < Forecast.CURRENT_SIZE) { return true; }
        var ttl = section == 0 ? 1200 : (section == 1 ? 10800 : 3600);
        var elapsed = now - stamps[section];
        if (stamps[section] == 0 || elapsed < 0 || elapsed >= ttl) { return true; }
        if (section == 2 && offset != null && hours.size() > 0 && hours[0][Forecast.EPOCH] <= now) { return true; }
        // Refresh daily highs on the first opening after midnight.
        return section == 1 && dayOf(stamps[section]) != dayOf(now);
    }

    function dayOf(epoch) {
        // Open-Meteo's daily times are midnight in the forecast location.
        // Unix day zero was Thursday. Garmin numbers Sunday as one.
        if (offset != null) { return ((epoch+offset)/86400+4)%7+1; }
        return Gregorian.info(new Time.Moment(epoch), Time.FORMAT_SHORT).day_of_week;
    }

    function hourOf(epoch) {
        if (offset != null) { return ((epoch+offset)/3600)%24; }
        return Gregorian.info(new Time.Moment(epoch), Time.FORMAT_SHORT).hour;
    }

    function firstHour(now) {
        var i = 0;
        var span = offset == null ? 3600 : 0;
        while (i < hours.size() && hours[i][Forecast.EPOCH] + span <= now) { ++i; }
        return i;
    }

    function displayTime() {
        return demo ? stamps[0] : Time.now().value();
    }

    // Forecasts normally include today followed by four future days.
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
        if (Source.METEO) {
            airIndex = 38;
            airTime = now;
        }
        current = [now, 3, 23, 24, 16, 225, 63, 16, 3, "Partly sunny", 1016.4, 16.1, 35];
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
