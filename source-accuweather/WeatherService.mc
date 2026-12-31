using Toybox.Communications as Http;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

class WeatherService {
    private var _token = "";
    private var _relay = "";
    private var _section = -1;
    private var _detailed = false;

    function configure() {
        _relay = Settings.text("relayUrl");
        _token = Settings.text(_relay.length() > 0 ? "relayToken" : "apiKey");
        return _token.length() > 0;
    }

    function endpoint(path, headers as Lang.Dictionary) {
        headers["Authorization"] = "Bearer " + _token;
        return (_relay.length() > 0 ? _relay : "https://dataservice.accuweather.com") + path;
    }

    function resolve(client, q) {
        _section = -1;
        client.status = "Finding city";
        client.request("/locations/v1/cities/geoposition/search", {"q"=>q, "toplevel"=>"true"});
    }

    function begin(client) {
        _section = -1;
        next(client);
    }

    private function next(client) {
        var now = Time.now().value();
        do {
            ++_section;
        } while (_section < 3 && !client.force && !client.data.needs(_section, now));
        if (_section >= 3) { client.finish(client.error); return; }
        // Extended forecasts exceed the BLE/heap budget on early devices.
        fetch(client, _section == 0 || _relay.length() > 0 || System.getSystemStats().totalMemory >= 131072);
    }

    private function fetch(client, full) {
        _detailed = full;
        var key = Http.encodeURL(client.data.key);
        var params = {"details"=>(full ? "true" : "false")};
        if (_section > 0) { params["metric"] = "true"; }
        if (_section == 0) {
            client.status = "Updating";
            client.request("/currentconditions/v1/" + key, params);
        } else if (_section == 1) {
            client.status = "Daily forecast";
            client.request("/forecasts/v1/daily/5day/" + key, params);
        } else {
            client.status = "Hourly forecast";
            client.request("/forecasts/v1/hourly/12hour/" + key, params);
        }
    }

    function response(client, code, payload) {
        if (code != 200) {
            var oversized = code == -402 || code == -403;
            if (_section >= 0 && oversized && _detailed) {
                fetch(client, false);
                return;
            }
            var message = client.errorText(code);
            if (code == 401) { message = "Check API key"; }
            if (code == 403) { message = "Check API plan"; }
            if (code == -400 || code == -401) { message = "Check key / plan"; }
            if (_section < 0 || code == 401 || code == 429 || (code < 0 && !oversized)) {
                client.finish(message);
                return;
            }
            client.error = message;
        } else if (_section == -1) {
            var key = Forecast.field(payload, "Key");
            var city = Forecast.field(payload, "LocalizedName");
            if (!(key instanceof Lang.String) || key.length() == 0) {
                client.finish("City not found");
                return;
            }
            client.resolved(key, city instanceof Lang.String ? city : "");
            return;
        } else {
            var rows;
            if (_section == 0) { rows = AccuWeather.current(payload); }
            else if (_section == 1) { rows = AccuWeather.days(payload); }
            else { rows = AccuWeather.hours(payload); }
            if (client.data.accept(_section, rows, Time.now().value())) {
                client.data.persist();
            } else {
                client.error = "Missing data";
            }
        }
        next(client);
    }
}
