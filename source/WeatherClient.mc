using Toybox.Communications as Http;
import Toybox.Lang;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

// One request at a time. Current conditions arrive first, then high/low,
// then the hourly strip. Each section has its own cache lifetime.
class WeatherClient {
    var data as WeatherStore;
    var busy = false;
    var status = "";
    var error = "";
    var missingKey = false;
    var locating = false;

    private var _apiKey = "";
    private var _relay = "";
    private var _fixed = "";
    private var _coordinates = "";
    private var _section = -1;
    private var _force = false;
    private var _detailed = false;
    private var _stopped = false;
    private var _gpsTimer = null;

    function initialize() {
        data = new WeatherStore();
    }

    function start(preview) {
        if (preview || Settings.read("demo") == true) {
            // A fixed example morning keeps daylight, icons and forecast times in sync.
            data.preview(Time.today().value() + 8*3600);
            return;
        }
        _relay = Settings.text("relayUrl");
        var credential = _relay.length() > 0 ? "relayToken" : "apiKey";
        configure(Settings.text(credential), Settings.text("locationKey"));
    }

    function configure(key, fixed) {
        _apiKey = key;
        _fixed = fixed;
        missingKey = _apiKey.length() == 0;
        if (!missingKey) { refresh(false, false); }
    }

    function stop() {
        _stopped = true;
        busy = false;
        endGps();
    }

    function refresh(force, gps) {
        if (busy || _stopped || missingKey || data.demo) { return; }
        busy = true;
        error = "";
        _force = force;
        _section = -1;
        var now = Time.now().value();
        if (_fixed.length() > 0) {
            data.selectLocation(_fixed, Settings.text("city"), now);
            next();
            return;
        }

        var saved = Settings.load("location-v1");
        if (saved instanceof Lang.Array && saved.size() == 4 && saved[0] instanceof Lang.String &&
            saved[1] instanceof Lang.String && saved[2] instanceof Lang.String &&
            saved[3] instanceof Lang.Number && now >= saved[3] && now - saved[3] < 604800) {
            _coordinates = saved[0];
            data.selectLocation(saved[1], saved[2], now);
        }
        if (!gps) {
            var last = Position.getInfo();
            if (last.position != null && last.accuracy != Position.QUALITY_NOT_AVAILABLE) {
                locate(last.position);
                return;
            }
            if (data.key.length() > 0) { next(); return; }
        }

        status = "Finding GPS";
        locating = true;
        try {
            _gpsTimer = new Timer.Timer();
            _gpsTimer.start(method(:gpsTimeout), 45000, false);
            Position.enableLocationEvents(Position.LOCATION_ONE_SHOT, method(:onPosition));
        } catch (ex) {
            gpsTimeout();
        }
        WatchUi.requestUpdate();
    }

    private function endGps() {
        if (_gpsTimer != null) {
            _gpsTimer.stop();
            _gpsTimer = null;
        }
        if (locating) {
            locating = false;
            Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
        }
    }

    function gpsTimeout() as Void {
        if (!locating) { return; }
        endGps();
        finish("No GPS fix");
    }

    function onPosition(info as Position.Info) as Void {
        if (_stopped || !locating || info.position == null ||
            info.accuracy == Position.QUALITY_NOT_AVAILABLE) { return; }
        endGps();
        locate(info.position);
    }

    function locate(position as Position.Location) {
        var deg = position.toDegrees();
        // The geocoder needs only a neighborhood, not a precise GPS track.
        var q = deg[0].format("%.2f") + "," + deg[1].format("%.2f");
        if (_coordinates.equals(q) && data.key.length() > 0) {
            next();
            return;
        }
        _coordinates = q;
        status = "Finding city";
        request("/locations/v1/cities/geoposition/search", {"q"=>q, "toplevel"=>"true"});
    }

    function next() {
        var now = Time.now().value();
        do {
            ++_section;
        } while (_section < 3 && !_force && !data.needs(_section, now));
        if (_section >= 3) { finish(error); return; }

        // Extended forecasts exceed the BLE/heap budget on early devices.
        fetch(_section == 0 || _relay.length() > 0 || System.getSystemStats().totalMemory >= 131072);
    }

    private function fetch(full) {
        _detailed = full;
        var key = Http.encodeURL(data.key);
        var params = {"details"=>(full ? "true" : "false")};
        if (_section > 0) { params["metric"] = "true"; }
        if (_section == 0) {
            status = "Updating";
            request("/currentconditions/v1/" + key, params);
        } else if (_section == 1) {
            status = "Daily forecast";
            request("/forecasts/v1/daily/5day/" + key, params);
        } else {
            status = "Hourly forecast";
            request("/forecasts/v1/hourly/12hour/" + key, params);
        }
    }

    function request(path, params) {
        var options = {
            :method => Http.HTTP_REQUEST_METHOD_GET,
            :responseType => Http.HTTP_RESPONSE_CONTENT_TYPE_JSON,
            :headers => {
                "Authorization" => "Bearer " + _apiKey,
                "Accept" => "application/json",
                "Content-Type" => Http.REQUEST_CONTENT_TYPE_URL_ENCODED
            }
        };
        WatchUi.requestUpdate();
        try {
            var origin = _relay.length() > 0 ? _relay : "https://dataservice.accuweather.com";
            Http.makeWebRequest(origin + path,
                params, options, method(:onReceive));
        } catch (ex) {
            finish("Check phone");
        }
    }

    // The SDK callback typedef omits top-level JSON arrays, although
    // Garmin Connect delivers these for current and hourly responses.
    function onReceive(code as Lang.Number, payload as Http.ContentType or Null) as Void {
        response(code, payload);
    }

    function response(code, payload) as Void {
        if (_stopped || !busy) { return; }
        if (code != 200) {
            // Some phone bridges have a smaller transfer limit than the
            // watch itself. Retry only the affected section, exactly once.
            var oversized = code == -402 || code == -403;
            if (_section >= 0 && oversized && _detailed) {
                fetch(false);
                return;
            }
            var message = errorText(code);
            if (_section < 0 || code == 401 || code == 429 || (code < 0 && !oversized)) {
                finish(message);
                return;
            }
            error = message;
        } else if (_section == -1) {
            var key = Forecast.field(payload, "Key");
            var city = Forecast.field(payload, "LocalizedName");
            if (!(key instanceof Lang.String) || key.length() == 0) {
                finish("City not found");
                return;
            }
            if (!(city instanceof Lang.String)) { city = ""; }
            var now = Time.now().value();
            data.selectLocation(key, city, now);
            Settings.save("location-v1", [_coordinates, key, city, now]);
        } else {
            var rows;
            if (_section == 0) { rows = Forecast.current(payload); }
            else if (_section == 1) { rows = Forecast.days(payload); }
            else { rows = Forecast.hours(payload); }

            if (data.accept(_section, rows, Time.now().value())) {
                data.persist();
            } else {
                error = "Missing data";
            }
        }
        next();
    }

    function errorText(code) {
        if (code == 401) { return "Check API key"; }
        if (code == 403) { return "Check API plan"; }
        if (code == 429) { return "API limit"; }
        if (code == 404 || code == 400) { return "Check location"; }
        if (code == -402 || code == -403) { return "Data too large"; }
        // Connect IQ can map an application/problem+json error to -400.
        if (code == -400 || code == -401) { return "Check key / plan"; }
        if (code == -300) { return "Timed out"; }
        if (code < 0) { return "Check phone"; }
        return "Service " + code.toString();
    }

    private function finish(message) {
        busy = false;
        status = "";
        error = message;
        WatchUi.requestUpdate();
    }
}
