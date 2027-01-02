import Toybox.Graphics;
import Toybox.Test;
import Toybox.Time;
import Toybox.WatchUi;

(:test)
function testNativeForecastFaces(logger) {
    var app = weatherApp();
    app.restart(true);
    app.client.data = new PageClock();
    var data = app.client.data;
    data.metric = true;
    data.place = "Québec";
    var view = new WeatherView(true);
    var display = new PageDisplay();
    display.check(view, "Feels Like");
    Test.assertEqual(Graphics.FONT_NUMBER_MEDIUM, display.fontOf("23"));
    Test.assertEqual(Graphics.FONT_SMALL, display.fontOf("Feels Like 24°"));
    Test.assertEqual(Graphics.FONT_SMALL, display.fontOf("5%"));
    Test.assertEqual(Graphics.FONT_LARGE, display.fontOf("26"));
    Test.assertEqual(Graphics.FONT_XTINY, display.fontOf("SW 16"));
    Test.assertEqual(Graphics.FONT_XTINY, display.fontOf("Québec"));
    app.client.savedGps = true;
    display.check(view, "Saved GPS");
    data.current[0] -= 1800;
    app.client.finish("No GPS fix");
    display.check(view, "No GPS fix");
    view.turn(1);
    display.check(view, "Hourly");
    Test.assertEqual(Graphics.FONT_SMALL, display.fontOf("Hourly"));
    Test.assertEqual(Graphics.FONT_MEDIUM, display.fontOf("24"));
    return true;
}

(:test)
function testNativeGlanceAndLocation(logger) {
    if (!Source.METEO) { return true; }
    var old = Settings.load(Source.LOCATION);
    var cache = Settings.load(Source.CACHE);
    var units = Settings.read("units");
    var fixed = Settings.text(Source.FIXED);
    var demo = Settings.read("demo");
    var now = Time.now().value();
    var store = new WeatherStore();
    store.preview(now);
    store.key = "40.71,-74.01";
    store.demo = false;
    store.persist();
    var display = new PageDisplay();
    var glance = new WeatherGlance();
    PropertyStore.setSetting("units", 1);
    PropertyStore.setSetting("demo", false);
    PropertyStore.setSetting(Source.FIXED, store.key);
    display.capture(glance);
    Test.assertEqual(Graphics.FONT_LARGE, display.fontOf("23°"));
    Test.assertEqual(Graphics.FONT_XTINY, display.fontOf("Partly sunny"));
    // Switching back to automatic must never retain a different fixed city.
    PropertyStore.setSetting(Source.FIXED, "");
    Settings.save(Source.LOCATION, ["47.61,-122.33","47.61,-122.33","",now,true]);
    display.capture(glance);
    Test.assert(display.contains("Open to update") && !display.contains("23°"));
    Settings.save(Source.LOCATION, [store.key,store.key,"",now-4000,true]);
    display.capture(glance);
    Test.assert(display.contains("Saved GPS") && display.contains("23°"));
    PropertyStore.setSetting("demo", true);
    display.capture(glance);
    Test.assertEqual(Graphics.FONT_MEDIUM, display.fontOf("Demo  23°"));
    Settings.save(Source.LOCATION, old);
    Settings.save(Source.CACHE, cache);
    PropertyStore.setSetting(Source.FIXED, fixed);
    PropertyStore.setSetting("units", units);
    PropertyStore.setSetting("demo", demo);
    return true;
}

(:test)
function testNativeNumberWidths(logger) {
    // Check the 965 shortcut for skipping digits that cannot fit on Now.
    var canvas = new WatchUi.Layer(null);
    var dc = canvas.getDc();
    var fonts = [Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM,
                 Graphics.FONT_NUMBER_MILD, Graphics.FONT_MEDIUM, Graphics.FONT_LARGE];
    var sizes = [152,128,103,61,71];
    for (var i = 0; i < fonts.size(); ++i) {
        var face = fonts[i];
        Test.assertEqual(sizes[i],dc.getFontHeight(face));
        for (var n = 0; n < 10; ++n) {
            var text = n.toString();
            var width = dc.getTextWidthInPixels(text,face);
            if (i == 0) {
                Test.assert(2*width+37 > 166 && 2*width+37+38 > 210);
            } else if (i == 1) {
                Test.assert(2*width+31 <= 166 && 3*width+31 > 210);
            }
        }
    }
    return true;
}
