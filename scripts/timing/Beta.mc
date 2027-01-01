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
        Timings.start = _started;
        var view = new TimingView(details);
        return [view, new BetaDelegate(view)];
    }

    // The compiler discovers the glance on the manifest's entry class.
    (:amoled, :glance, :glanceEntry)
    function getGlanceView() { return [new WeatherGlance()]; }
}

class BetaDelegate extends MeasuredDelegate {
    function initialize(view as WeatherView) { MeasuredDelegate.initialize(view); }

    function presentMenu(menu) {
        menu.addItem("Beta 1.2 timings", :timings);
        WatchUi.pushView(menu, new BetaMenu(), WatchUi.SLIDE_UP);
    }
}

class BetaMenu extends WeatherMenu {
    function initialize() { WeatherMenu.initialize(); }

    function onMenuItem(item as Lang.Symbol) as Void {
        if (item == :timings) {
            WatchUi.pushView(Timings.menu(), new WatchUi.MenuInputDelegate(), WatchUi.SLIDE_UP);
        } else {
            WeatherMenu.onMenuItem(item);
        }
    }
}
