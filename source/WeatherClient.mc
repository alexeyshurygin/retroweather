using Toybox.Communications as Http;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;
import Toybox.Timer;

// A session owns GPS and a single outstanding HTTP request. Each build
// includes only one WeatherService, so unused providers cost no watch RAM.
class WeatherClient {
    var data as WeatherStore;
    var service as WeatherService;
    var busy = false;
    var status = "";
    var error = "";
    var missingKey = false;
    var locating = false;
    var fixed = "";
    var force = false;
    var pending = false;
    var savedGps = false;

    private var _coordinates = "";
    private var _fixAt = 0;
    private var _candidate;
    private var _candidateAt;
    private var _gpsQueued = false;
    private var _stopped = false;
    private var _timer = null;

    function initialize() {
        data = new WeatherStore();
        service = new WeatherService();
    }

    function start(preview) {
        if (preview || Settings.read("demo") == true) {
            data.preview(Time.today().value() + 8*3600);
            return;
        }
        fixed = Settings.text(Source.FIXED);
        missingKey = !service.configure();
        if (missingKey) { return; }
        // The initial frame uses only local data. GPS and HTTP can take
        // arbitrarily long, even when a recent forecast is available.
        pending = true;
        restore();
        if (data.current == null) {
            status = data.key.length() > 0 ? "Updating" : "Finding GPS";
        }
    }

    function afterPaint() {
        if (!pending || _timer != null) { return; }
        try {
            _timer = new Timer.Timer();
            _timer.start(method(:resume), 50, false);
        } catch (ex) {
            // If no timer is available, still allow a first refresh.
            resume();
        }
    }

    function resume() as Void {
        if (!pending) { return; }
        _timer = null;
        refresh(false, false);
    }

    function stop() {
        _stopped = true;
        _gpsQueued = false;
        pending = false;
        busy = false;
        endGps();
    }

    private function restore() {
        var now = Time.now().value();
        if (fixed.length() > 0) {
            data.loadLocation(fixed, Settings.text("city"), now, pending);
            return;
        }

        var saved = WeatherLocation.read(Settings.load(Source.LOCATION), now);
        if (saved != null) {
            _coordinates = saved[0];
            _fixAt = saved.size() == 5 ? saved[3] : 0;
            savedGps = WeatherLocation.isFallback(saved, now);
            data.loadLocation(saved[1], saved[2], now, pending);
        }
    }

    function locationLabel() {
        if (fixed.length() > 0) { return "Fixed location"; }
        if (_gpsQueued) { return "GPS queued"; }
        if (locating) { return "Finding GPS"; }
        if (_coordinates.length() == 0) { return "No GPS fix"; }
        if (_fixAt == 0) { return "Saved GPS"; }
        var age = Time.now().value()-_fixAt;
        return age < 60 ? "GPS now" : "GPS " + Forecast.ageLabel(age);
    }

    function locationValue() {
        return fixed.length() > 0 ? fixed : _coordinates;
    }

    function refresh(forceUpdate, gps) {
        if (_stopped || missingKey || data.demo) { return; }
        if (busy) {
            // A forecast or optional air request can still be in flight
            // when the user selects Update GPS. Keep that explicit request.
            if (gps && !locating && fixed.length() == 0) { _gpsQueued = true; }
            return;
        }
        var initial = pending;
        pending = false;
        cancelTimer();
        data.completeForecast();
        if (!initial || forceUpdate || gps) { restore(); }
        busy = true;
        error = "";
        status = "";
        force = forceUpdate;
        if (fixed.length() > 0) { startForecast(false); return; }
        if (!gps) {
            var last = null;
            try { last = lastPosition(); } catch (ex) {}
            if (usePosition(last, false)) { return; }
            // Older releases recorded when a location was written, even
            // for an undated fix. Keep that forecast readable offline, but
            // verify the place before requesting any new weather for it.
            if (data.key.length() > 0 && _fixAt > 0) { startForecast(false); return; }
        }

        status = "Finding GPS";
        locating = true;
        try {
            _timer = new Timer.Timer();
            _timer.start(method(:gpsTimeout), 45000, false);
            // Some receivers first return a last-known fix. Keep listening
            // only until an actual fix arrives or the same 45 s limit fires.
            watchGps(Position.LOCATION_CONTINUOUS);
        } catch (ex) {
            gpsTimeout();
        }
        weatherApp().changed();
    }

    function lastPosition() { return Position.getInfo(); }

    function watchGps(mode) {
        Position.enableLocationEvents(mode, method(:onPosition));
    }

    private function cancelTimer() {
        if (_timer != null) {
            _timer.stop();
            _timer = null;
        }
    }

    private function endGps() {
        cancelTimer();
        if (locating) {
            locating = false;
            try {
                watchGps(Position.LOCATION_DISABLE);
            } catch (ex) {
                // The OS may have rejected the GPS request.
            }
        }
    }

    function gpsTimeout() as Void {
        if (!locating) { return; }
        endGps();
        finish("No GPS fix");
    }

    function onPosition(info as Position.Info) as Void {
        if (!_stopped && locating) { usePosition(info, true); }
    }

    private function usePosition(info, live) {
        if (info == null || info.position == null ||
            info.accuracy == Position.QUALITY_NOT_AVAILABLE) { return false; }
        var now = Time.now().value();
        var stamp = info.when == null ? null : info.when.value();
        if (live) {
            if (info.accuracy == Position.QUALITY_LAST_KNOWN) { return false; }
            // Older watches can omit the timestamp on a live callback.
            if (stamp == null) { stamp = now; }
            if (stamp < now-60 || stamp > now+5 || stamp < _fixAt) { return false; }
            if (stamp > now) { stamp = now; }
            endGps();
        } else if (stamp == null || stamp > now || stamp <= now-WeatherLocation.RECENT ||
                   stamp <= _fixAt) {
            return false;
        }
        locate(info.position, stamp);
        return true;
    }

    function locate(position as Position.Location, stamp) {
        var deg = position.toDegrees();
        var q = deg[0].format("%.2f") + "," + deg[1].format("%.2f");
        if (_coordinates.equals(q) && data.key.length() > 0) {
            var changed = savedGps;
            if (force || changed || stamp-_fixAt >= 300) { saveFix(q, stamp); }
            startForecast(changed);
            return;
        }
        // Keep the previous location coherent if city lookup fails.
        _candidate = q;
        _candidateAt = stamp;
        service.resolve(self, q);
    }

    private function saveFix(q, stamp) {
        _coordinates = q;
        _fixAt = stamp;
        savedGps = false;
        Settings.save(Source.LOCATION, [q, data.key, data.place, stamp, true]);
    }

    function resolved(key, city) {
        data.selectLocation(key, city, Time.now().value());
        saveFix(_candidate, _candidateAt);
        startForecast(true);
    }

    // Returning to an unchanged forecast requires no second draw.
    private function startForecast(changed) {
        var now = Time.now().value();
        if (!force && !data.needs(0, now) && !data.needs(1, now) && !data.needs(2, now)) {
            busy = false;
            status = "";
            if (changed) { weatherApp().changed(); }
            return;
        }
        service.begin(self);
    }

    function request(path, params) {
        var headers = {
            "Accept" => "application/json",
            "Content-Type" => Http.REQUEST_CONTENT_TYPE_URL_ENCODED
        };
        var url = service.endpoint(path, headers);
        var options = {
            :method => Http.HTTP_REQUEST_METHOD_GET,
            :responseType => Http.HTTP_RESPONSE_CONTENT_TYPE_JSON,
            :headers => headers
        };
        weatherApp().changed();
        try {
            Http.makeWebRequest(url, params, options, method(:onReceive));
        } catch (ex) {
            // Handle a synchronous connection failure like an asynchronous
            // one, including the optional air-quality fallback.
            response(-101, null);
        }
    }

    function onReceive(code as Lang.Number, payload as Http.ContentType or Null) as Void {
        response(code, payload);
    }

    function response(code, payload) as Void {
        if (_stopped || !busy) { return; }
        service.response(self, code, payload);
    }

    function errorText(code) {
        if (code == 429) { return "API limit"; }
        if (code == 404 || code == 400) { return "Check location"; }
        if (code == -402 || code == -403) { return "Data too large"; }
        if (code == -300) { return "Timed out"; }
        if (code < 0) { return "Check phone"; }
        return "Service " + code.toString();
    }

    function finish(message) {
        busy = false;
        status = "";
        error = message;
        if (_gpsQueued) {
            _gpsQueued = false;
            refresh(true, true);
            return;
        }
        weatherApp().changed();
    }
}
