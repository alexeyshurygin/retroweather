import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// The 965 has a separate graphics pool. Prepare adjacent pages one at a
// time after the screen is visible. A fast scroll can always draw directly.
class FastWeatherView extends WeatherView {
    // Twelve hours give us two additional four-hour groups. All eight
    // destinations share the same six-layer budget.
    private var _layers as Lang.Array = new [WeatherPage.COUNT+2];
    private var _active = -1;
    private var _direction = 1;
    private var _revision = -1;
    private var _savedAges as Lang.Array = new [3];
    private var _day = -1;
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

    function moreHours() as Boolean {
        if (!WeatherView.moreHours()) { return false; }
        if (_timer != null) { _timer.stop(); }
        return true;
    }

    private function hourSlot(index) {
        return index == 0 ? WeatherPage.HOURLY : WeatherPage.COUNT+index-1;
    }

    private function slot() {
        return page == WeatherPage.HOURLY ? hourSlot(group) : page;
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

    // Same resolution as Forecast.ageLabel, without building strings.
    private function labelTime(elapsed) {
        if (elapsed < 60) { return 0; }
        return elapsed < 3600 ? elapsed/60 : 60+elapsed/3600;
    }

    private function available() {
        var app = weatherApp();
        var client = app.client;
        var data = client.data;
        if (client.pending || client.missingKey || data.current == null ||
            data.days.size() == 0 || data.hours.size() == 0 ||
            (_revision >= 0 && _revision != app.revision)) {
            return false;
        }
        var now = data.displayTime();
        var first = data.firstHour(now);
        if (first == data.hours.size()) { return false; }
        // Saved forecasts are still useful while updating or offline.
        // The app revision covers request state and response changes.
        // Time alone can change the local day, Saved labels and AQI.
        for (var i = 0; i < 3; ++i) {
            if (data.stamps[i] == 0) { return false; }
            var saved = data.needs(i, now) ? labelTime(now-data.stamps[i]) : -1;
            if (_revision < 0) { _savedAges[i] = saved; }
            else if (_savedAges[i] != saved) { return false; }
        }
        var day = data.dayOf(now);
        var elapsed = now-data.current[Forecast.EPOCH];
        var age = elapsed < 1200 || (elapsed < 3600 && client.error.length() == 0 &&
            data.place.length() > 0) ? 0 : labelTime(elapsed);
        var air = data.airIndex != null && now-data.airTime < 7200;
        if (_revision < 0) {
            _revision = app.revision;
            _day = day;
            _firstHour = first;
            _age = age;
            _air = air;
        }
        return _day == day && _firstHour == first && _age == age && _air == air;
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
        var target = slot();
        if (_layers[target] == null) { target = -1; }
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
        var extra = false;
        if (page == WeatherPage.HOURLY) {
            var groups = (weatherApp().client.data.hours.size()-_firstHour+3)/4;
            if (group > 0) {
                next = hourSlot((group+1)%groups);
                back = groups == 2 ? slot() : hourSlot((group+groups-1)%groups);
            } else if (groups > 1 && _compact && _layers[count] == null && layerCount() < count) {
                // A tap can advance through the hours. Prepare this after
                // the next page, without displacing a regular page for it.
                extra = true;
            }
        }
        var target = _layers[next] == null ? next : (extra ? count : back);
        if (_layers[target] != null) { return; }

        // Six opaque 16-bit pages use the same space as three 32-bit
        // pages. Only create pages the wearer has approached. If the
        // firmware cannot provide a compact layer, reuse up to three.
        if (_compact && !paintPage(target, spareLayer(count, next, back))) {
            _compact = false;
            // If only the speculative hourly group failed, the current
            // page and its two neighbors may already fill the whole pool.
            if (extra && target == count) {
                if (_layers[back] == null) { schedule(75); }
                return;
            }
        }
        if (!_compact && !paintPage(target, spareLayer(3, next, back))) {
            _disabled = true;
            return;
        }
        if ((extra && target == next) || _layers[back] == null) { schedule(extra ? 75 : 180); }
    }

    private function layerCount() {
        var used = 0;
        for (var i = 0; i < _layers.size(); ++i) {
            if (_layers[i] != null) { ++used; }
        }
        return used;
    }

    private function spareLayer(limit, next, back) {
        var used = layerCount();
        // Recycle the extra hourly groups first on normal page turns.
        var current = slot();
        var spare = null;
        for (var i = _layers.size()-1; used >= limit && i >= 0; --i) {
            if (i != current && i != next && i != back && _layers[i] != null) {
                spare = _layers[i];
                _layers[i] = null;
                --used;
            }
        }
        return spare;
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
            if (target >= WeatherPage.COUNT) {
                view.page = WeatherPage.HOURLY;
                view.group = target-WeatherPage.COUNT+1;
            } else {
                view.page = target;
            }
            view.render(dc);
            _layers[target] = layer;
            return true;
        } catch (ex) {
            // A low graphics pool must never prevent ordinary navigation.
            return false;
        }
    }
}
