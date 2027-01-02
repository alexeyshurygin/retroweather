import Toybox.Graphics;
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
    private var _fonts as Lang.Array = [];
    private var _smooth = false;
    var frames = 0;

    function initialize() {
        // A single simulator-backed drawing surface stands in for the screen.
        _canvas = new WatchUi.Layer(null);
        _dc = _canvas.getDc();
    }

    function capture(view) {
        _labels = [];
        _fonts = [];
        _smooth = false;
        view.render(self);
    }

    function check(view, expected) {
        capture(view);
        var layers = view.getLayers();
        Test.assert(layers == null || layers.size() == 0);
        Test.assert(_labels.size() >= 3);
        Test.assert(contains(expected));
    }

    function fontOf(text) {
        for (var i = 0; i < _labels.size(); ++i) {
            if (_labels[i].equals(text)) { return _fonts[i]; }
        }
        return null;
    }

    function contains(fragment) {
        for (var i = 0; i < _labels.size(); ++i) {
            if (_labels[i].find(fragment) != null) { return true; }
        }
        return false;
    }

    function drawText(x,y,font,label,align) {
        // Font resources can match the native widths yet draw different
        // edges. Check what each page actually sends to the display.
        Test.assert(font instanceof Lang.Number);
        Test.assert(_smooth);
        _labels.add(label);
        _fonts.add(font);
        _dc.drawText(x,y,font,label,align);
    }
    function clear() { _dc.clear(); }
    function getWidth() { return _dc.getWidth(); }
    function getHeight() { return _dc.getHeight(); }
    function getFontHeight(f) { return _dc.getFontHeight(f); }
    function getTextWidthInPixels(s,f) { return _dc.getTextWidthInPixels(s,f); }
    function setAntiAlias(a) { _smooth = a; _dc.setAntiAlias(a); }
    function setPenWidth(w) { _dc.setPenWidth(w); }
    function setColor(f,b) { _dc.setColor(f,b); }
    function drawLine(x,y,u,v) { _dc.drawLine(x,y,u,v); }
    function drawArc(x,y,r,d,a,b) { _dc.drawArc(x,y,r,d,a,b); }
    function drawBitmap(x,y,img) {
        if (img instanceof Graphics.BufferedBitmap) {
            Test.assertEqual(454, img.getWidth());
            Test.assertEqual(454, img.getHeight());
            Test.assertEqual(0, x);
            Test.assertEqual(0, y);
            ++frames;
        }
        _dc.drawBitmap(x,y,img);
    }
    function drawCircle(x,y,r) { _dc.drawCircle(x,y,r); }
    function fillCircle(x,y,r) { _dc.fillCircle(x,y,r); }
    function fillPolygon(points) { _dc.fillPolygon(points); }
    function fillRectangle(x,y,w,h) { _dc.fillRectangle(x,y,w,h); }
}

(:test)
class PageBuffer extends NextForecast {
    var evicted = false;
    function initialize() { NextForecast.initialize(); }
    function cachedFrame(image) { return evicted ? null : NextForecast.cachedFrame(image); }
}

(:test)
class PageView extends WeatherView {
    var buffer;
    function initialize() { WeatherView.initialize(true); }
    function newForecast() { buffer = new PageBuffer(); return buffer; }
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

(:test)
function testPreparedForecastAndFallback(logger) {
    var app = weatherApp();
    app.restart(true);
    var data = new PageClock();
    app.client.data = data;
    data.touch = true;
    data.metric = true;
    var display = new PageDisplay();
    var view = new PageView();
    view.present(display);
    view.buffer.prepare();
    view.turn(1);
    view.present(display);
    Test.assertEqual(1, display.frames);
    Test.assert(view.onSource(332,389));
    view.buffer.prepare();
    view.buffer.evicted = true;
    view.turn(1);
    view.present(display);
    Test.assertEqual(1, display.frames);
    Test.assert(display.contains("Daily"));
    view.buffer.evicted = false;
    view.buffer.prepare();
    // A settings or network change invalidates even a resident image.
    data.metric = false;
    app.changed();
    view.turn(1);
    view.present(display);
    Test.assertEqual(1, display.frames);
    Test.assert(display.contains("Temp."));
    // An expired AQI must not survive through the cached page.
    data.airIndex = 38;
    data.airTime = data.now-7199;
    view.buffer.prepare();
    ++data.now;
    view.turn(1);
    view.present(display);
    Test.assertEqual(1, display.frames);
    Test.assert(display.contains("Dew Point"));
    var buffer = view.buffer;
    view.onHide();
    buffer.prepare();
    Test.assert(!buffer.show(display,WeatherPage.PRESSURE,0));
    return true;
}

(:test)
function testPreparedForecastReverseAndHourly(logger) {
    var app = weatherApp();
    app.restart(true);
    var view = new PageView();
    var display = new PageDisplay();
    view.present(display);
    view.buffer.prepare();
    view.turn(1);
    Test.assert(view.moreHours());
    view.present(display);
    Test.assertEqual(0,display.frames);
    Test.assert(display.contains("Hourly"));
    view.buffer.prepare();
    view.turn(-1);
    view.present(display);
    Test.assertEqual(0,display.frames);
    view.buffer.prepare();
    view.turn(-1);
    view.present(display);
    Test.assertEqual(1,display.frames);
    Test.assert(!view.onSource(332,389));
    view.buffer.prepare();
    app.client.busy = true;
    view.turn(-1);
    view.present(display);
    Test.assert(display.contains("Dew Point"));
    Test.assertEqual(1,display.frames);
    view.onHide();
    app.restart(true);
    return true;
}

(:test)
function testReverseScrollAndTimedInvalidation(logger) {
    var app = weatherApp();
    app.restart(true);
    var data = new PageClock();
    app.client.data = data;
    data.touch = true;
    var display = new PageDisplay();
    var view = new PageView();
    view.present(display);
    for (var i = 0; i < WeatherPage.COUNT; ++i) {
        view.buffer.prepare();
        view.turn(1);
        view.present(display);
    }
    Test.assertEqual(WeatherPage.COUNT, display.frames);
    // Immediately reverse direction before the timer can run.
    view.turn(-1);
    view.present(display);
    Test.assertEqual(WeatherPage.COUNT+1, display.frames);
    data.current[Forecast.EPOCH] = data.now-1200;
    data.place = "";
    view.turn(1);
    view.present(display);
    Test.assertEqual(WeatherPage.COUNT+1, display.frames);
    Test.assert(display.contains(Forecast.ageLabel(1200)));
    // The first column changed while the widget was open.
    data.hours[0][Forecast.EPOCH] = data.now;
    view.turn(1);
    view.present(display);
    Test.assertEqual(WeatherPage.COUNT+1, display.frames);
    Test.assert(display.contains("Saved") || !Source.METEO);
    view.onHide();
    app.restart(true);
    return true;
}
