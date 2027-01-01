import Toybox.Test;
import Toybox.WatchUi;

// Simulate a watch that rejects compact layers or has no graphics pool
// left. Count allocations so a test also catches rebuilding on every turn.
(:test)
class LimitedPageView extends FastWeatherView {
    var allocated = 0;
    var attempts = 0;
    var acceptsCompact;
    private var _limit;

    function initialize(limit) {
        FastWeatherView.initialize(true);
        _limit = limit;
        acceptsCompact = limit >= WeatherPage.COUNT;
    }

    function createLayer(compact) {
        ++attempts;
        if ((compact && !acceptsCompact) || allocated >= _limit) { return null; }
        ++allocated;
        return FastWeatherView.createLayer(compact);
    }
}

(:test)
function testPartialCompactPool(logger) {
    weatherApp().restart(true);
    var view = new LimitedPageView(3);
    view.acceptsCompact = true;
    var canvas = new WatchUi.Layer(null);
    var dc = canvas.getDc();
    view.render(dc);
    // Populate Hourly, Daily and Now in that order.
    var turns = [1, 1, -1];
    for (var i = 0; i < turns.size(); ++i) {
        if (i < 2) { view.prepare(); }
        Test.assert(view.turn(turns[i]));
        view.render(dc);
    }
    view.prepare();
    view.prepare(); // No room for another group.
    Test.assertEqual(3, view.allocated);
    Test.assertEqual(4, view.attempts);
    for (var i = 0; i < 2; ++i) {
        Test.assert(view.turn(-1));
        view.render(dc);
        Test.assertEqual(1, view.getLayers().size());
        view.prepare();
    }
    Test.assertEqual(4, view.attempts);
    view.onHide();
    return true;
}

(:test)
function testPageMemoryLimits(logger) {
    weatherApp().restart(true);
    var limits = [0, 3, WeatherPage.COUNT];
    for (var i = 0; i < limits.size(); ++i) {
        var limit = limits[i];
        var view = new LimitedPageView(limit);
        var canvas = new WatchUi.Layer(null);
        var dc = canvas.getDc();
        view.render(dc);
        for (var j = 0; j < 2*WeatherPage.COUNT; ++j) {
            view.prepare();
            Test.assert(view.turn(j < WeatherPage.COUNT ? 1 : -1));
            view.render(dc);
            var layers = view.getLayers();
            if (limit == 0) {
                Test.assert(layers == null || layers.size() == 0);
            } else {
                Test.assert(layers != null && layers.size() == 1);
                // Release the test canvas so all of the graphics pool is
                // available for subsequent pages, just as on the watch.
                canvas = null;
                dc = layers[0].getDc();
            }
        }
        // Browse all three groups and then resume ordinary page turns.
        Test.assert(view.turn(1));
        view.render(dc);
        for (var j = 0; j < 6; ++j) {
            view.prepare();
            Test.assert(view.moreHours());
            view.render(dc);
            if (limit > 0 && j >= 3) {
                Test.assertEqual(1, view.getLayers().size());
            }
        }
        for (var j = 0; j < WeatherPage.COUNT; ++j) {
            view.prepare();
            Test.assert(view.turn(1));
            view.render(dc);
            if (limit > 0) { Test.assertEqual(1, view.getLayers().size()); }
        }
        Test.assertEqual(limit, view.allocated);
        Test.assertEqual(limit == 0 ? 2 : (limit == 3 ? 4 : limit), view.attempts);
        view.onHide();
        dc = null;
        canvas = null;
    }
    return true;
}

(:test)
function testPageTimeChanges(logger) {
    var app = weatherApp();
    app.restart(true);
    var data = app.client.data;
    var view = new FastWeatherView(true);
    var canvas = new WatchUi.Layer(null);
    var dc = canvas.getDc();
    view.render(dc);
    view.prepare();
    // The demo clock is controllable without waiting for the next minute.
    data.stamps[0] += 60;
    Test.assert(view.turn(1));
    view.render(dc);
    Test.assertEqual(1, view.getLayers().size());
    view.prepare();
    data.hours[0][Forecast.EPOCH] = data.displayTime()-3600;
    Test.assert(view.turn(1));
    view.render(dc);
    var layers = view.getLayers();
    Test.assert(layers == null || layers.size() == 0);
    view.onHide();
    return true;
}

(:test)
function testPreparedPages(logger) {
    var app = weatherApp();
    app.restart(true);
    var view = new FastWeatherView(true);
    var canvas = new WatchUi.Layer(null);
    var dc = canvas.getDc();
    view.render(dc);
    view.prepare();
    Test.assert(view.turn(1));
    view.render(dc);
    Test.assertEqual(1, view.getLayers().size());

    // A different four-hour group must never reuse the first four hours.
    var first = view.getLayers()[0];
    Test.assert(view.moreHours());
    view.render(dc);
    var layers = view.getLayers();
    Test.assert(layers == null || layers.size() == 0);
    view.prepare();
    Test.assert(view.moreHours());
    view.render(dc);
    Test.assertEqual(2, view.group);
    Test.assert(view.getLayers()[0] != first);
    Test.assert(view.moreHours());
    view.render(dc);
    Test.assertEqual(0, view.group);
    Test.assert(view.getLayers()[0] == first);
    view.prepare();
    Test.assert(view.turn(1));
    view.render(dc);
    Test.assertEqual(1, view.getLayers().size());

    // Menu changes and a new client invalidate prepared pixels immediately.
    var menu = new WeatherMenu();
    var units = Settings.read("units");
    menu.onMenuItem(:units);
    view.render(dc);
    layers = view.getLayers();
    Test.assert(layers == null || layers.size() == 0);
    PropertyStore.setSetting("units", units);
    view.prepare();
    app.restart(true);
    Test.assert(view.turn(1));
    view.render(dc);
    layers = view.getLayers();
    Test.assert(layers == null || layers.size() == 0);
    view.onHide();
    view.prepare();
    return true;
}

(:test)
class PageClock extends WeatherStore {
    var now = 1728043200; // Noon UTC

    function initialize() {
        WeatherStore.initialize();
        preview(now);
        demo = false;
        offset = 0;
        place = "Home";
    }

    function displayTime() { return now; }
}

(:test)
function testSavedPagesDuringRefresh(logger) {
    var app = weatherApp();
    app.restart(true);
    var data = new PageClock();
    app.client.data = data;
    data.stamps[0] = data.now-1210;
    data.current[Forecast.EPOCH] = data.now-1259;
    app.client.busy = true;
    app.client.status = "Updating";
    var view = new FastWeatherView(true);
    var canvas = new WatchUi.Layer(null);
    var dc = canvas.getDc();
    view.render(dc);
    view.prepare();
    Test.assert(view.turn(1));
    view.render(dc);
    Test.assertEqual(1, view.getLayers().size());
    app.client.finish("Check phone");
    view.render(dc);
    var layers = view.getLayers();
    Test.assert(layers == null || layers.size() == 0);
    // From Hourly the idle callbacks prepare Daily, the next four
    // hours, then Now with the updated error label.
    for (var i = 0; i < 3; ++i) { view.prepare(); }
    Test.assert(view.turn(-1));
    view.render(dc);
    Test.assertEqual(1, view.getLayers().size());
    // The saved reading crosses 21 minutes before the response stamp.
    ++data.now;
    view.render(dc);
    layers = view.getLayers();
    Test.assert(layers == null || layers.size() == 0);
    view.onHide();
    return true;
}

(:test)
function testShortHourlyForecast(logger) {
    var app = weatherApp();
    app.restart(true);
    var data = new PageClock();
    app.client.data = data;
    data.now += 6*3600;
    var view = new LimitedPageView(3);
    var canvas = new WatchUi.Layer(null);
    var dc = canvas.getDc();
    view.render(dc);
    view.prepare();
    Test.assert(view.turn(1));
    view.render(dc);
    Test.assert(view.moreHours());
    view.render(dc);
    view.prepare();
    for (var i = 0; i < 2; ++i) {
        Test.assert(view.moreHours());
        view.render(dc);
        Test.assertEqual(i, view.group);
        Test.assertEqual(1, view.getLayers().size());
    }
    // Four hours remain. The second group is no longer a valid target.
    data.now += 2*3600;
    view.render(dc);
    Test.assertEqual(0, view.group);
    Test.assert(!view.moreHours());
    var layers = view.getLayers();
    Test.assert(layers == null || layers.size() == 0);
    view.onHide();
    return true;
}

(:test)
function testPreparedPageExpiry(logger) {
    var app = weatherApp();
    app.restart(true);
    var canvas = new WatchUi.Layer(null);
    var dc = canvas.getDc();
    for (var i = 0; i < 5; ++i) {
        var data = new PageClock();
        app.client.data = data;
        if (i == 0) { data.stamps[0] = data.now-1199; }
        if (i == 1) { data.stamps[0] = data.now-1259; }
        if (i == 2) { data.stamps[2] = data.now-7199; }
        if (i == 3) { data.airIndex = 38; data.airTime = data.now-7199; }
        if (i == 4) {
            // Cross midnight with an already-stale daily forecast and
            // no simultaneous change to the first hourly reading.
            data.offset = 43199;
            data.stamps[1] = data.now-15000;
        }
        var view = new FastWeatherView(true);
        view.render(dc);
        view.prepare();
        Test.assert(view.turn(1));
        view.render(dc);
        Test.assertEqual(1, view.getLayers().size());
        ++data.now;
        view.render(dc);
        var layers = view.getLayers();
        Test.assert(layers == null || layers.size() == 0);
        view.onHide();
    }
    return true;
}
