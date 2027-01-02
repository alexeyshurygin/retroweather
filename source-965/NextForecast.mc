using Toybox.Graphics as G;
import Toybox.Lang;
import Toybox.Timer;

// At most one unpinned reference per page, for the lifetime of this view.
// Only render the next forecast after navigation pauses. The display must
// always work if the graphics pool reclaims every single surface.
class NextForecast {
    private var _images as Lang.Array = new [WeatherPage.COUNT];
    private var _timer as Timer.Timer?;
    private var _painter as WeatherView?;
    private var _direction = 1;
    private var _previous = -1;
    private var _target = -1;
    private var _revision = -1;
    private var _disabled = false;

    function close() {
        if (_timer != null) { _timer.stop(); _timer = null; }
        _target = -1;
        for (var i = 0; i < _images.size(); ++i) { _images[i] = null; }
        _painter = null;
    }

    // Recheck all time-dependent labels, including immediately before
    // copying a page. The refresh callback need not run at the hour boundary.
    private function fresh(page) {
        var app = weatherApp();
        var client = app.client;
        if (_revision != app.revision || client == null || client.pending ||
            client.busy || client.missingKey || client.error.length() != 0) { return false; }
        var data = client.data;
        if (data.demo) { return true; }
        var now = data.displayTime();
        if (data.current == null || data.hours.size() == 0 || data.days.size() == 0 ||
            data.needs(0,now) || data.needs(1,now) || data.needs(2,now) ||
            data.firstHour(now) != 0) { return false; }
        if (page == WeatherPage.NOW) {
            return !client.savedGps && now-data.current[Forecast.EPOCH] < 1200;
        }
        return page != WeatherPage.AIR_QUALITY || data.airIndex == null || now-data.airTime < 7200;
    }

    function schedule(page) {
        if (_disabled) { return; }
        var app = weatherApp();
        if (_revision != app.revision) {
            if (_revision >= 0) { close(); }
            _revision = app.revision;
        }
        if (_previous >= 0 && page != _previous) {
            _direction = page == (_previous+1)%WeatherPage.COUNT ? 1 : -1;
        }
        _previous = page;
        var next = (page+WeatherPage.COUNT+_direction)%WeatherPage.COUNT;
        if (_target == next) { return; }
        if (_target >= 0) { _timer.stop(); _target = -1; }
        if (_images[next] != null || app.client.busy || app.client.missingKey ||
            app.client.data.current == null) { return; }
        try {
            if (_timer == null) { _timer = new Timer.Timer(); }
            _target = next;
            _timer.start(method(:prepare), 150, false);
        } catch (ex) {
            _disabled = true;
            close();
        }
    }

    function prepare() as Void {
        var target = _target;
        _target = -1;
        if (target < 0 || !fresh(target)) { return; }
        try {
            var image = G.createBufferedBitmap({:width=>454, :height=>454, :colorDepth=>16});
            var b = image.get() as G.BufferedBitmap?;
            if (b == null) { return; }
            if (_painter == null) { _painter = new WeatherView(true); }
            _painter.page = target;
            _painter.group = 0;
            _painter.render(b.getDc());
            _images[target] = image;
        } catch (ex) {
            _disabled = true;
            close();
        }
    }

    function cachedFrame(image) {
        // A reacquired resource can be valid but empty. Only use the pixels
        // when Garmin confirms they survived since the last access.
        var b = image.get() as G.BufferedBitmap?;
        return b != null && b.isCached() ? b : null;
    }

    function show(dc, page, group) {
        var image = _images[page];
        if (image == null || group != 0) { return false; }
        if (!fresh(page)) { _images[page] = null; return false; }
        try {
            var b = cachedFrame(image);
            if (b == null) { _images[page] = null; return false; }
            dc.drawBitmap(0, 0, b);
            return true;
        } catch (ex) {
            _disabled = true;
            close();
            return false;
        }
    }
}
