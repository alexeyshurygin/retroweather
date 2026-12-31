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

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var text = "Weather Now";
        var line = "Open to update";
        var city = Application.Properties.getValue(Source.FIXED);
        var saved = Application.Storage.getValue(Source.CACHE);
        var units = Application.Properties.getValue("units");
        var metric = units == 1 || (units == 0 && System.getDeviceSettings().temperatureUnits == System.UNIT_METRIC);
        var demo = Application.Properties.getValue("demo") == true;
        // The glance process cannot call the foreground widget's drawing code.
        var attribution = demo ? null : Source.glanceAttribution();
        var showReading = false;
        if (demo) {
            text = metric ? "23°" : "73°";
        } else if (attribution == null) {
            line = "Set API key";
        } else if (saved instanceof Lang.Array && (saved.size() == 5 || saved.size() == 8) &&
                   (city == null || city.equals("") || city.equals(saved[0]))) {
            var reading = saved[2];
            if (reading instanceof Lang.Array && reading.size() == 10 &&
                reading[0] instanceof Lang.Number && (reading[2] instanceof Lang.Number ||
                reading[2] instanceof Lang.Float || reading[2] instanceof Lang.Double ||
                reading[2] instanceof Lang.Long)) {
                var age = Time.now().value() - reading[0];
                if (age >= 0 && age < 86400) {
                    text = Math.round(metric ? reading[2] : reading[2] * 1.8 + 32).toNumber().toString() + "°";
                    line = age >= 3600 ? (age/3600).toString() + "h ago" : reading[9];
                    if (!(line instanceof Lang.String)) { line = "Weather"; }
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
            if (dc.getTextWidthInPixels(text, font) > w*3/8) { font = Graphics.FONT_SMALL; }
            dc.drawText(w/5, h/2, font, text, center);
            if (dc.getTextWidthInPixels(line, Graphics.FONT_XTINY) > w*3/5) { line = "Weather"; }
            dc.drawText(w*2/3, h/3, Graphics.FONT_XTINY, line, center);
            if (attribution instanceof Lang.String) {
                dc.setColor(0xaaaaaa, Graphics.COLOR_TRANSPARENT);
                dc.drawText(w*2/3, h*2/3, Graphics.FONT_XTINY, attribution, center);
            } else {
                var mark = WatchUi.loadResource(attribution);
                dc.drawBitmap(w*2/3-mark.getWidth()/2, h*2/3-mark.getHeight()/2, mark);
            }
        } else {
            var titleFont = dc.getTextWidthInPixels(text, Graphics.FONT_SMALL) > w-8 ?
                Graphics.FONT_XTINY : Graphics.FONT_SMALL;
            dc.drawText(w/2, h/3, titleFont, text, center);
            dc.setColor(0x00aaff, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w/2, h*2/3, Graphics.FONT_XTINY, line, center);
        }
    }
}
