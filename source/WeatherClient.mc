using Toybox.Communications as Http;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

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

    private var _coordinates = "";
    private var _stopped = false;
    private var _gpsTimer = null;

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
        if (!missingKey) { refresh(false, false); }
    }

    function stop() {
        _stopped = true;
        busy = false;
        endGps();
    }

    function refresh(forceUpdate, gps) {
        if (busy || _stopped || missingKey || data.demo) { return; }
        busy = true;
        error = "";
        force = forceUpdate;
        var now = Time.now().value();
        if (fixed.length() > 0) {
            data.selectLocation(fixed, Settings.text("city"), now);
            service.begin(self);
            return;
        }

        var saved = Settings.load(Source.LOCATION);
        if (saved instanceof Lang.Array && saved.size() == 4 && saved[0] instanceof Lang.String &&
            saved[1] instanceof Lang.String && saved[2] instanceof Lang.String &&
            saved[3] instanceof Lang.Number && now >= saved[3] && now - saved[3] < 604800) {
            _coordinates = saved[0];
            data.selectLocation(saved[1], saved[2], now);
        }
        if (!gps) {
            var last = null;
            try { last = Position.getInfo(); } catch (ex) {}
            if (last != null && last.position != null && last.accuracy != Position.QUALITY_NOT_AVAILABLE) {
                locate(last.position);
                return;
            }
            if (data.key.length() > 0) { service.begin(self); return; }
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
            try {
                Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
            } catch (ex) {
                // The OS may have rejected the one-shot request.
            }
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
        var q = deg[0].format("%.2f") + "," + deg[1].format("%.2f");
        if (_coordinates.equals(q) && data.key.length() > 0) {
            service.begin(self);
            return;
        }
        _coordinates = q;
        service.resolve(self, q);
    }

    function resolved(key, city) {
        var now = Time.now().value();
        data.selectLocation(key, city, now);
        Settings.save(Source.LOCATION, [_coordinates, key, city, now]);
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
        WatchUi.requestUpdate();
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
        WatchUi.requestUpdate();
    }
}
