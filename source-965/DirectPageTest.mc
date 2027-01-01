import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

// Record text sent to the supplied display on every render. Checking only
// the page index or the list of attached layers misses a blank display.
(:test)
class PageDisplay {
    private var _canvas;
    private var _dc;
    private var _labels as Lang.Array = [];

    function initialize() {
        // A single simulator-backed drawing surface stands in for the screen.
        _canvas = new WatchUi.Layer(null);
        _dc = _canvas.getDc();
    }

    function check(view, expected) {
        _labels = [];
        view.render(self);
        var layers = view.getLayers();
        Test.assert(layers == null || layers.size() == 0);
        Test.assert(_labels.size() >= 3);
        Test.assert(contains(expected));
    }

    function contains(fragment) {
        for (var i = 0; i < _labels.size(); ++i) {
            if (_labels[i].find(fragment) != null) { return true; }
        }
        return false;
    }

    function drawText(x,y,font,label,align) {
        _labels.add(label);
        _dc.drawText(x,y,font,label,align);
    }
    function clear() { _dc.clear(); }
    function getWidth() { return _dc.getWidth(); }
    function getHeight() { return _dc.getHeight(); }
    function getFontHeight(f) { return _dc.getFontHeight(f); }
    function getTextWidthInPixels(s,f) { return _dc.getTextWidthInPixels(s,f); }
    function setAntiAlias(a) { _dc.setAntiAlias(a); }
    function setPenWidth(w) { _dc.setPenWidth(w); }
    function setColor(f,b) { _dc.setColor(f,b); }
    function drawLine(x,y,u,v) { _dc.drawLine(x,y,u,v); }
    function drawArc(x,y,r,d,a,b) { _dc.drawArc(x,y,r,d,a,b); }
    function drawBitmap(x,y,img) { _dc.drawBitmap(x,y,img); }
    function drawCircle(x,y,r) { _dc.drawCircle(x,y,r); }
    function fillCircle(x,y,r) { _dc.fillCircle(x,y,r); }
    function fillPolygon(points) { _dc.fillPolygon(points); }
    function fillRectangle(x,y,w,h) { _dc.fillRectangle(x,y,w,h); }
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
        for (var i = 0; i < days.size(); ++i) {
            days[i][0] = now-now%86400+i*86400;
        }
    }

    function displayTime() { return now; }
}

(:test)
function testAllPagesDrawOnDisplay(logger) {
    var app = weatherApp();
    var display = new PageDisplay();
    var labels = ["Feels Like", "Hourly", "Daily", "Temp.", "Dew Point", "Pressure"];
    for (var mode = 0; mode < 2; ++mode) {
        app.restart(true);
        if (mode == 1) { app.client.data = new PageClock(); }
        var data = app.client.data;
        var pair = app.screen(true) as Lang.Array;
        var view = pair[0];
        var keys = pair[1];
        for (var i = 0; i <= 2*WeatherPage.COUNT; ++i) {
            if (i > 0) {
                Test.assert(i <= WeatherPage.COUNT ? keys.onNextPage() : keys.onPreviousPage());
            }
            display.check(view,labels[view.page]);
            Test.assertEqual(mode == 0,display.contains("Demo"));
            if (view.page == WeatherPage.HOURLY) {
                for (var j = 1; j <= 3; ++j) {
                    Test.assert(keys.onSelect());
                    var hour = data.hourOf(data.hours[4*(j%3)][Forecast.EPOCH]);
                    display.check(view,Forecast.hourLabel(hour,data.clock24));
                }
            }
        }
        Test.assertEqual(WeatherPage.NOW,view.page);
    }
    return true;
}

(:test)
function testSavedPagesDuringRefresh(logger) {
    var app = weatherApp();
    app.restart(true);
    var data = new PageClock();
    app.client.data = data;
    var display = new PageDisplay();
    var view = (app.screen(true) as Lang.Array)[0];
    data.stamps[0] = data.now-1210;
    data.current[Forecast.EPOCH] = data.now-1259;
    app.client.busy = true;
    app.client.status = "Updating";
    display.check(view,"Updating");
    Test.assert(view.turn(1));
    display.check(view,"Hourly");
    app.client.finish("Check phone");
    display.check(view,"Hourly");
    Test.assert(view.turn(-1));
    display.check(view,"Saved " + Forecast.ageLabel(1259));
    ++data.now;
    display.check(view,"Saved " + Forecast.ageLabel(1260));
    data.metric = true;
    display.check(view,"Feels Like 24°");
    data.metric = false;
    display.check(view,"Feels Like 75°");
    app.restart(true);
    display.check(view,"Demo");
    return true;
}

(:test)
function testShortHourlyForecast(logger) {
    var app = weatherApp();
    app.restart(true);
    var data = new PageClock();
    app.client.data = data;
    var display = new PageDisplay();
    var view = (app.screen(true) as Lang.Array)[0];
    data.now += 6*3600;
    Test.assert(view.turn(1));
    display.check(view,"Saved");
    Test.assert(view.moreHours());
    display.check(view,"Saved");
    Test.assertEqual(1,view.group);
    data.now += 2*3600;
    display.check(view,"Saved");
    Test.assertEqual(0,view.group);
    Test.assert(!view.moreHours());
    return true;
}

(:test)
function testPageExpiry(logger) {
    var app = weatherApp();
    app.restart(true);
    var data = new PageClock();
    app.client.data = data;
    var display = new PageDisplay();
    var view = (app.screen(true) as Lang.Array)[0];
    data.stamps[2] = data.now-3599;
    Test.assert(view.turn(1));
    display.check(view,"Hourly");
    ++data.now;
    display.check(view,"Saved");
    Test.assert(view.turn(1));
    data.offset = 43198;
    display.check(view,"Daily");
    ++data.now;
    display.check(view,"Saved");
    data.offset = 0;
    if (Source.METEO) {
        view.page = WeatherPage.AIR_QUALITY;
        data.airTime = data.now-7199;
        display.check(view,"38");
        ++data.now;
        display.check(view,"Dew Point");
        Test.assert(!display.contains("38"));
    }
    return true;
}
