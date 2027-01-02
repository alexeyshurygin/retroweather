import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Glances may run before the main app. Use only stored data, no GPS or HTTP.
(:glance)
class WeatherGlance extends WatchUi.GlanceView {
    function initialize() { GlanceView.initialize(); }

    private function metric() {
        var units = Application.Properties.getValue("units");
        return units == 1 || (units == 0 && System.getDeviceSettings().temperatureUnits == System.UNIT_METRIC);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        render(dc);
    }

    function render(dc) as Void {
        dc.setAntiAlias(true);
        var w = dc.getWidth();
        var h = dc.getHeight();
        var text = null;
        var line = "Open to update";
        var demo = Application.Properties.getValue("demo") == true;
        // The glance process cannot call the foreground widget's drawing code.
        var attribution = demo ? null : Source.glanceAttribution();
        var live = !demo && (Source.METEO || attribution != null);
        var saved = live ? Application.Storage.getValue(Source.CACHE) : null;
        var fixed = saved != null ? Application.Properties.getValue(Source.FIXED) : null;
        var showReading = false;
        if (demo) {
            text = metric() ? "23°" : "73°";
        } else if (!Source.METEO && attribution == null) {
            line = "Set API key";
        } else if (saved instanceof Lang.Array && (saved.size() == 5 || saved.size() == 8) &&
                   saved[0] instanceof Lang.String) {
            // A previous fixed forecast must disappear when switching to GPS.
            // A new fix must also invalidate the old place before HTTP returns.
            var now = Time.now().value();
            var automatic = fixed == null || fixed.equals("");
            var location = automatic ? WeatherLocation.read(Application.Storage.getValue(Source.LOCATION), now) : null;
            var matches = automatic ? (location != null && saved[0].equals(location[1])) : fixed.equals(saved[0]);
            var reading = saved[2];
            if (matches && reading instanceof Lang.Array && (reading.size() == 10 || reading.size() == 13) &&
                reading[0] instanceof Lang.Number && (reading[2] instanceof Lang.Number ||
                reading[2] instanceof Lang.Float || reading[2] instanceof Lang.Double ||
                reading[2] instanceof Lang.Long)) {
                var age = now - reading[0];
                if (age >= 0 && age < 86400) {
                    text = Math.round(metric() ? reading[2] : reading[2] * 1.8 + 32).toNumber().toString() + "°";
                    line = age >= 3600 ? (age/3600).toString() + "h ago" : reading[9];
                    if (automatic && WeatherLocation.isFallback(location, now)) { line = "Saved GPS"; }
                    showReading = true;
                }
            }
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var center = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        if (demo) {
            dc.drawText(w/2, h/2, Graphics.FONT_MEDIUM, "Demo  " + text, center);
        } else if (showReading) {
            var font = Graphics.FONT_LARGE;
            if (dc.getTextWidthInPixels(text, font) > w*3/8) {
                font = Graphics.FONT_SMALL;
            }
            dc.drawText(w/5, h/2, font, text, center);
            if (!(line instanceof Lang.String)) { line = WatchUi.loadResource(Rez.Strings.AppName); }
            if (dc.getTextWidthInPixels(line, Graphics.FONT_XTINY) > w*3/5) {
                line = WatchUi.loadResource(Rez.Strings.AppName) as Lang.String;
            }
            dc.drawText(w*2/3, attribution == null ? h/2 : h/3, Graphics.FONT_XTINY, line, center);
            if (attribution != null) {
                var mark = WatchUi.loadResource(attribution);
                dc.drawBitmap(w*2/3-mark.getWidth()/2, h*2/3-mark.getHeight()/2, mark);
            }
        } else {
            text = WatchUi.loadResource(Rez.Strings.AppName) as Lang.String;
            var titleFont = Graphics.FONT_SMALL;
            if (dc.getTextWidthInPixels(text, titleFont) > w-8) { titleFont = Graphics.FONT_XTINY; }
            dc.drawText(w/2, h/3, titleFont, text, center);
            dc.setColor(0x00aaff, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w/2, h*2/3, Graphics.FONT_XTINY, line, center);
        }
    }
}
