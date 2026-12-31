import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class WeatherApp extends Application.AppBase {
    var client as WeatherClient?;

    function initialize() {
        AppBase.initialize();
    }

    function restart(preview) {
        if (client != null) { client.stop(); }
        client = new WeatherClient();
        client.start(preview);
        WatchUi.requestUpdate();
    }

    function getInitialView() {
        restart(false);
        // The 965 launches an interactive app from its glance. Older watches
        // reserve UP/DOWN on the root view for the system's widget loop.
        var view = new WeatherView(System.getDeviceSettings().screenWidth >= 400);
        return [view, new WeatherDelegate(view)];
    }

    (:amoled, :glance)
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
