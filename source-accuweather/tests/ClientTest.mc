import Toybox.Lang;
import Toybox.Position;
import Toybox.Test;
import Toybox.Time;

// Exercise the production request queue with controlled replies and no network.
(:test)
class RecordingClient extends WeatherClient {
    var count = 0;
    var lastPath = "";
    var params as Lang.Dictionary = {};

    function initialize() {
        WeatherClient.initialize();
    }

    function request(path, query) {
        ++count;
        lastPath = path;
        params = query;
    }

    function begin() {
        Settings.save("forecast-v1", []);
        fixed = "349727"; refresh(false, false);
    }
}

(:test)
function testOfflinePreview(logger) {
    var offline = new RecordingClient();
    offline.start(false);
    Test.assert(offline.missingKey);
    offline.refresh(true, true);
    Test.assertEqual(0, offline.count);
    var preview = new RecordingClient();
    preview.start(true);
    preview.refresh(true, true);
    Test.assert(preview.data.demo && !preview.busy);
    Test.assertEqual(0, preview.count);
    return true;
}

(:test)
function testRequestQueue(logger) {
    var client = new RecordingClient();
    client.begin();
    Test.assert(client.busy);
    Test.assertEqual("/currentconditions/v1/349727", client.lastPath);
    Test.assertEqual("true", client.params["details"]);
    client.refresh(true, false);
    Test.assertEqual(1, client.count);
    client.response(200, Fixtures.sampleObservation());
    Test.assert(client.data.current != null);
    Test.assertEqual("/forecasts/v1/daily/5day/349727", client.lastPath);
    Test.assertEqual("true", client.params["metric"]);
    var detail = Toybox.System.getSystemStats().totalMemory >= 131072 ? "true" : "false";
    Test.assertEqual(detail, client.params["details"]);
    client.response(200, Fixtures.sampleDays());
    Test.assertEqual("/forecasts/v1/hourly/12hour/349727", client.lastPath);
    Test.assertEqual(detail, client.params["details"]);
    client.response(200, Fixtures.sampleHours());
    Test.assertEqual(2, client.data.days.size());
    Test.assertEqual(2, client.data.hours.size());
    Test.assert(!client.busy && client.error.equals(""));
    client.refresh(false, false);
    Test.assertEqual(3, client.count);
    client.refresh(true, false);
    Test.assertEqual(4, client.count);
    client.response(200, []);
    client.response(503, null);
    client.response(-101, null);
    Test.assert(!client.busy);
    Test.assertEqual("Check phone", client.error);
    Test.assertEqual(2, client.data.days.size());
    Test.assertEqual(2, client.data.hours.size());
    Test.assert(client.data.current != null);
    return true;
}

(:test)
function testAuthorizationAndLimit(logger) {
    var client = new RecordingClient();
    client.begin();
    client.response(401, null);
    Test.assert(!client.busy && client.error.equals("Check API key"));
    Test.assertEqual(1, client.count);
    client.refresh(true, false);
    client.response(429, {});
    Test.assert(!client.busy && client.error.equals("API limit"));
    Test.assertEqual(2, client.count);
    client.refresh(true, false);
    client.stop();
    client.response(200, Fixtures.sampleObservation());
    Test.assert(!client.busy && client.data.current == null);
    Test.assertEqual(3, client.count);
    return true;
}

(:test)
function testSizeFallback(logger) {
    var client = new RecordingClient();
    client.begin();
    client.response(-402, null);
    Test.assertEqual("/currentconditions/v1/349727", client.lastPath);
    Test.assertEqual("false", client.params["details"]);
    client.response(-403, null);
    Test.assertEqual(3, client.count);
    Test.assertEqual("/forecasts/v1/daily/5day/349727", client.lastPath);
    client.response(200, Fixtures.sampleDays());
    client.response(200, Fixtures.sampleHours());
    Test.assert(!client.busy && client.error.equals("Data too large"));
    Test.assertEqual(2, client.data.hours.size());
    return true;
}

(:test)
function testGeoposition(logger) {
    var client = new RecordingClient();
    client.busy = true;
    var position = new Position.Location({:latitude=>40.7128, :longitude=>-74.0060, :format=>:degrees});
    client.locate(position, Time.now().value());
    Test.assertEqual("/locations/v1/cities/geoposition/search", client.lastPath);
    Test.assertEqual("40.71,-74.01", client.params["q"]);
    client.response(200, {"Key"=>"349727", "LocalizedName"=>"New York"});
    Test.assertEqual("New York", client.data.place);
    Test.assertEqual("349727", client.data.key);
    client.stop();
    return true;
}
