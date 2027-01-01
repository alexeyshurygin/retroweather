import Toybox.Test;
import Toybox.WatchUi;

// Simulate a watch that rejects compact layers or has no graphics pool
// left. Count allocations so a test also catches rebuilding on every turn.
(:test)
class LimitedPageView extends FastWeatherView {
    var allocated = 0;
    var attempts = 0;
    private var _limit;

    function initialize(limit) {
        FastWeatherView.initialize(true);
        _limit = limit;
    }

    function createLayer(compact) {
        ++attempts;
        if ((compact && _limit < WeatherPage.COUNT) || allocated >= _limit) { return null; }
        ++allocated;
        return FastWeatherView.createLayer(compact);
    }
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
    Test.assert(view.moreHours());
    view.render(dc);
    var layers = view.getLayers();
    Test.assert(layers == null || layers.size() == 0);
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
