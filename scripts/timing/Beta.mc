using Toybox.Graphics as G;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// The existing private beta keeps the regular glance, forecast and menu.
// Its last menu item gives the tester local timings for this session.
class BetaApp extends WeatherApp {
    private var _started;

    function initialize() {
        _started = System.getTimer();
        WeatherApp.initialize();
    }

    function screen(details) {
        var view = new TimingView(details);
        var pair = [view, new BetaDelegate(view)];
        Timings.ready(_started);
        return pair;
    }

    // The compiler discovers the glance on the manifest's entry class.
    (:amoled, :glance, :glanceEntry)
    function getGlanceView() { return [new WeatherGlance()]; }
}

class BetaDelegate extends MeasuredDelegate {
    function initialize(view as WeatherView) { MeasuredDelegate.initialize(view); }

    function presentMenu(menu) {
        menu.addItem("Beta 1.3 timings", :timings);
        WatchUi.pushView(menu, new BetaMenu(), WatchUi.SLIDE_UP);
    }
}

class BetaMenu extends WeatherMenu {
    function initialize() { WeatherMenu.initialize(); }

    function onMenuItem(item as Lang.Symbol) as Void {
        if (item == :timings) {
            WatchUi.pushView(new TimingSummary(), new TimingDetails(), WatchUi.SLIDE_UP);
        } else {
            WeatherMenu.onMenuItem(item);
        }
    }
}

// Fit startup, rendering and navigation in one photo on both screen sizes.
class TimingSummary extends WatchUi.View {
    function initialize() { View.initialize(); }

    function onUpdate(dc as G.Dc) as Void {
        dc.setColor(G.COLOR_WHITE, G.COLOR_BLACK);
        dc.clear();
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }
        var w = dc.getWidth();
        var h = dc.getHeight();
        var wait = Timings.first-Timings.paint-Timings.setup;
        var lines = [
            Timings.source + " " + Timings.first + " ms",
            "Setup " + Timings.setup + "   Wait " + wait,
            "Draw " + Timings.paint + "   Sky " + Timings.sky,
            Timings.reading == null ? "No reading" : "Weather " + Timings.reading,
            Timings.last == null ? "No turns yet" : "Turn " + Timings.last + "   Max " + Timings.worst,
            w < 400 ? "Turns " + Timings.count : "Prepared " + Timings.hits + "/" + Timings.count,
            "START details"
        ];
        for (var i = 0; i < lines.size(); ++i) {
            var font = i == 0 ? G.FONT_SMALL : G.FONT_XTINY;
            if (dc.getTextWidthInPixels(lines[i],font) > w*7/10) { font = G.FONT_XTINY; }
            dc.setColor(i == 0 ? 0x00aaff : (i == 6 ? 0xaaaaaa : G.COLOR_WHITE),G.COLOR_TRANSPARENT);
            dc.drawText(w/2, h*(17+11*i)/100, font, lines[i], G.TEXT_JUSTIFY_CENTER | G.TEXT_JUSTIFY_VCENTER);
        }
    }
}

class TimingDetails extends WatchUi.BehaviorDelegate {
    function initialize() { BehaviorDelegate.initialize(); }
    function onSelect() as Boolean {
        WatchUi.pushView(Timings.menu(), new WatchUi.MenuInputDelegate(), WatchUi.SLIDE_UP);
        return true;
    }
    function onTap(event as WatchUi.ClickEvent) as Boolean { return onSelect(); }
}
