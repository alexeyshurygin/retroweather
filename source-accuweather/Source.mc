import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

module Source {
    const NAME = "AccuWeather.com";
    const URL = "https://www.accuweather.com/";
    const CACHE = "forecast-v1";
    const LOCATION = "location-v1";
    const FIXED = "locationKey";
    const METEO = false;

    (:amoled, :glance)
    function glanceAttribution() {
        var relay = Application.Properties.getValue("relayUrl");
        var name = relay instanceof Lang.String && relay.length() > 0 ? "relayToken" : "apiKey";
        var key = Application.Properties.getValue(name);
        return key instanceof Lang.String && key.length() > 0 ? Rez.Drawables.Provider : null;
    }

    function draw(dc, x, y) {
        var logo = WatchUi.loadResource(Rez.Drawables.Provider);
        dc.drawBitmap(x-logo.getWidth()/2, y-logo.getHeight()/2, logo);
    }
}
