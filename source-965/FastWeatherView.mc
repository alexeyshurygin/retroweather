import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// The 965 has a separate graphics pool. Prepare adjacent pages one at a
// time after the screen is visible. A fast scroll can always draw directly.
class FastWeatherView extends WeatherView {
    private var _layers as Lang.Array = new [WeatherPage.COUNT];
    private var _active = -1;
    private var _direction = 1;
    private var _revision = -1;
    private var _firstHour = -1;
    private var _age = -1;
    private var _air = false;
    private var _timer = null;
    private var _compact = true;
    private var _disabled = false;

    function initialize(details) {
        WeatherView.initialize(details);
    }

    function turn(delta) as Boolean {
        if (_timer != null) { _timer.stop(); }
        _direction = delta;
        return WeatherView.turn(delta);
    }

    private function resetPages() {
        if (_active >= 0) { clearLayers(); }
        _active = -1;
        _revision = -1;
        for (var i = 0; i < _layers.size(); ++i) { _layers[i] = null; }
    }

    function onHide() as Void {
        if (_timer != null) { _timer.stop(); _timer = null; }
        resetPages();
    }

    private function available() {
        var app = weatherApp();
        var client = app.client;
        var data = client.data;
        if (client.pending || client.busy || client.missingKey || client.error.length() > 0 ||
            data.current == null || data.days.size() == 0 || data.hours.size() == 0) {
            return false;
        }
        var now = data.displayTime();
        if (!data.demo && (data.needs(0, now) || data.needs(1, now) || data.needs(2, now))) {
            return false;
        }
        // Crossing a wall-clock minute usually changes no pixels. Check
        // the visible hourly range and the age actually shown on Now.
        var first = data.firstHour(now);
        var age = (now-data.current[Forecast.EPOCH])/60;
        if (age < 20 || (age < 60 && data.place.length() > 0)) { age = 0; }
        var air = data.airIndex != null && now-data.airTime < 7200;
        if (_revision < 0) {
            _revision = app.revision;
            _firstHour = first;
            _age = age;
            _air = air;
        }
        return _revision == app.revision && _firstHour == first && _age == age && _air == air;
    }

    private function schedule(delay) {
        if (_disabled) { return; }
        try {
            if (_timer == null) { _timer = new Timer.Timer(); }
            _timer.start(method(:prepare), delay, false);
        } catch (ex) {
            _disabled = true;
        }
    }

    function render(dc) as Void {
        if (_revision >= 0 && (_disabled || !available())) { resetPages(); }
        var target = group == 0 && _layers[page] != null ? page : -1;
        if (_active != target) {
            if (_active >= 0) { clearLayers(); }
            if (target >= 0) { addLayer(_layers[target]); }
            _active = target;
        }
        if (_active < 0) { WeatherView.render(dc); }
        schedule(100);
    }

    function prepare() as Void {
        if (_timer == null || _disabled || !available()) { return; }
        var count = WeatherPage.COUNT;
        var next = (page+_direction+count)%count;
        var back = (page-_direction+count)%count;
        var target = _layers[next] == null ? next : back;
        if (_layers[target] != null) { return; }

        // Six opaque 16-bit pages use the same space as three 32-bit
        // pages. Only create pages the wearer has approached. If the
        // firmware cannot provide a compact layer, reuse up to three.
        if (_compact && !paintPage(target, null)) { _compact = false; }
        if (!_compact) {
            var spare = null;
            for (var i = 0; i < count; ++i) {
                if (i != page && i != next && i != back && _layers[i] != null) {
                    spare = _layers[i];
                    _layers[i] = null;
                }
            }
            if (!paintPage(target, spare)) { _disabled = true; return; }
        }
        if (_layers[back] == null) { schedule(180); }
    }

    function createLayer(compact) {
        return new WatchUi.Layer(compact ? {:colorDepth=>16} : null);
    }

    private function paintPage(target, layer) as Boolean {
        try {
            if (layer == null) { layer = createLayer(_compact); }
            if (layer == null) { return false; }
            var dc = layer.getDc();
            if (dc == null) { return false; }
            var view = new WeatherView(true);
            view.page = target;
            view.render(dc);
            _layers[target] = layer;
            return true;
        } catch (ex) {
            // A low graphics pool must never prevent ordinary navigation.
            return false;
        }
    }
}
