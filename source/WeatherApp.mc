import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class WeatherApp extends Application.AppBase {
    var client as WeatherClient?;
    var revision = 0;

    function initialize() {
        AppBase.initialize();
    }

    function restart(preview) {
        var replacing = client != null;
        if (replacing) { client.stop(); }
        client = new WeatherClient();
        client.start(preview);
        // WatchUi already schedules the initial frame when it shows a view.
        if (replacing) { changed(); }
    }

    // Page turns only change the viewport. Data and settings changes also
    // invalidate any already prepared forecast pages.
    function changed() {
        ++revision;
        WatchUi.requestUpdate();
    }

    (:amoled)
    function makeView(details) { return new FastWeatherView(details); }

    (:mip)
    function makeView(details) { return new WeatherView(details); }

    function getInitialView() {
        restart(false);
        // The 965 launches an interactive app from its glance. Older watches
        // reserve UP/DOWN on the root view for the system's widget loop.
        return screen(client.data.interactive);
    }

    function screen(details) {
        var view = makeView(details);
        return [view, new WeatherDelegate(view)];
    }

    (:amoled, :glance, :glanceEntry)
    function getGlanceView() {
        return [new WeatherGlance()];
    }

    function onSettingsChanged() as Void {
        if (client != null) { restart(false); }
    }

    function onStop(state) as Void {
        if (client != null) { client.stop(); }
    }
}

function weatherApp() as WeatherApp {
    return Application.getApp() as WeatherApp;
}
