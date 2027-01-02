import Toybox.Lang;
import Toybox.WatchUi;

class WeatherDelegate extends WatchUi.BehaviorDelegate {
    private var _view as WeatherView;

    function initialize(view as WeatherView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean { return _view.turn(1); }
    function onPreviousPage() as Boolean { return _view.turn(-1); }

    function onSelect() as Boolean {
        var client = weatherApp().client;
        if (client.missingKey) {
            weatherApp().restart(true);
            if (_view.interactive) { return true; }
        }
        if (!_view.interactive) {
            var details = weatherApp().screen(true) as Lang.Array;
            // The details view opens on the same Now screen as the widget.
            WatchUi.pushView(details[0], details[1], WatchUi.SLIDE_IMMEDIATE);
        } else if (_view.page == WeatherPage.HOURLY && _view.moreHours()) {
            return true;
        } else {
            return onMenu();
        }
        return true;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var point = event.getCoordinates();
        if (_view.onSource(point[0], point[1])) {
            openProvider();
            return true;
        }
        return onSelect();
    }

    function createMenu() {
        var menu = new WatchUi.Menu();
        var place = weatherApp().client.data.place;
        menu.setTitle(place.length() > 0 ? place : Rez.Strings.AppName);
        return menu;
    }

    function onMenu() as Boolean {
        var client = weatherApp().client;
        var data = client.data;
        var menu = createMenu();
        if (!data.demo && !client.missingKey) {
            menu.addItem("Refresh", :refresh);
            if (client.fixed.length() == 0) {
                menu.addItem("Update GPS", :gps);
            }
            menu.addItem("Location", :location);
        }
        if (!data.demo) { menu.addItem("Preview", :demo); }
        if (data.demo && Settings.read("demo") != true) { menu.addItem("Exit preview", :exitDemo); }
        menu.addItem(data.metric ? "Use °F / mph" : "Use °C / km/h", :units);
        menu.addItem("Pressure units", :pressureUnits);
        if (Source.METEO) {
            menu.addItem("Data sources", :sources);
        } else {
            menu.addItem(Source.NAME, :provider);
        }
        presentMenu(menu);
        return true;
    }

    function presentMenu(menu) {
        WatchUi.pushView(menu, new WeatherMenu(), WatchUi.SLIDE_UP);
    }
}

class WeatherMenu extends WatchUi.MenuInputDelegate {
    function initialize() {
        MenuInputDelegate.initialize();
    }

    function onMenuItem(item as Lang.Symbol) as Void {
        var client = weatherApp().client;
        if (item == :refresh || item == :gps) { client.refresh(true, item == :gps); }
        if (item == :demo || item == :exitDemo) { weatherApp().restart(item == :demo); }
        if (item == :location) {
            var location = new WatchUi.Menu();
            location.setTitle("Location");
            location.addItem(client.locationLabel(), :info);
            var value = client.locationValue();
            if (value.length() > 0) { location.addItem(value, :info); }
            if (client.fixed.length() == 0) { location.addItem("Update GPS", :gps); }
            WatchUi.pushView(location, new WeatherMenu(), WatchUi.SLIDE_UP);
            return;
        }
        if (item == :pressureUnits) {
            var units = new WatchUi.Menu();
            units.setTitle("Pressure units");
            var ids = [:mmHg, :hPa, :inHg];
            for (var i = 0; i < ids.size(); ++i) {
                var label = Forecast.pressureUnitLabel(i);
                units.addItem(i == client.data.pressureUnit ? label + " *" : label, ids[i]);
            }
            WatchUi.pushView(units, new WeatherMenu(), WatchUi.SLIDE_UP);
            return;
        }
        if (item == :sources) {
            var sources = new WatchUi.Menu();
            sources.setTitle("Data sources");
            sources.addItem(Source.NAME, :provider);
            sources.addItem("CAMS ENSEMBLE", :cams);
            sources.addItem("CC BY 4.0", :license);
            WatchUi.pushView(sources, new WeatherMenu(), WatchUi.SLIDE_UP);
            return;
        }
        if (item == :provider) { openProvider(); }
        if (item == :cams) { openWeatherLink("https://open-meteo.com/en/docs/air-quality-api"); }
        if (item == :license) { openWeatherLink("https://creativecommons.org/licenses/by/4.0/"); }
        if (item == :units) {
            client.data.metric = !client.data.metric;
            PropertyStore.setSetting("units", client.data.metric ? 1 : 2);
        }
        if (item == :mmHg || item == :hPa || item == :inHg) {
            var unit = item == :hPa ? Forecast.HPA : (item == :inHg ? Forecast.INHG : Forecast.MMHG);
            PropertyStore.setSetting("pressureUnit", unit);
            client.data.pressureUnit = unit;
        }
        weatherApp().changed();
    }
}

function openProvider() {
    openWeatherLink(Source.URL);
}

function openWeatherLink(url) {
    try {
        Toybox.Communications.openWebPage(url, null, null);
    } catch (ex) {
        weatherApp().client.error = "Check phone";
        weatherApp().changed();
    }
}
