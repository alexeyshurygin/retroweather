import Toybox.Lang;
import Toybox.Test;
import Toybox.Position;
import Toybox.Time;

// Feed the real client a dated position without using radio or network.
(:test)
class LocationClient extends MeteoClient {
    var sample;
    var watching = false;

    function initialize() { MeteoClient.initialize(); }
    function lastPosition() { return sample; }
    function watchGps(mode) { watching = mode != Position.LOCATION_DISABLE; }

    function fix(accuracy, stamp, home) as Position.Info {
        var info = Position.getInfo();
        info.position = new Position.Location({:latitude=>home ? 40.71 : 47.61,
            :longitude=>home ? -74.01 : -122.33, :format=>:degrees});
        info.accuracy = accuracy;
        info.when = stamp == null ? null : new Time.Moment(stamp);
        sample = info;
        return info;
    }
}

(:test)
function testFirstOpenWithoutGps(logger) {
    var now = Time.now().value();
    var old = Settings.load(Source.LOCATION);
    PropertyStore.setSetting(Source.FIXED, "");
    Settings.save(Source.LOCATION, []);
    Settings.save(Source.CACHE, []);
    // Stale or undated positions must never seed the first forecast.
    var bad = [null, now-3600, now+3600];
    for (var i = 0; i < bad.size(); ++i) {
        var c = new LocationClient();
        c.fix(Position.QUALITY_LAST_KNOWN, bad[i], false);
        c.start(false);
        Test.assert(c.pending && !c.watching && c.count == 0);
        c.resume();
        Test.assert(c.watching && c.locating && c.count == 0);
        c.onPosition(c.fix(Position.QUALITY_LAST_KNOWN, now, false));
        c.onPosition(c.fix(Position.QUALITY_NOT_AVAILABLE, now, false));
        c.onPosition(c.fix(Position.QUALITY_USABLE, now-4000, false));
        Test.assert(c.watching && c.locating && c.count == 0);
        c.gpsTimeout();
        Test.assert(!c.watching && !c.busy && c.error.equals("No GPS fix"));
        c.onPosition(c.fix(Position.QUALITY_GOOD, now, false));
        Test.assertEqual(0, c.count);
        c.refresh(true, true);
        c.onPosition(c.fix(Position.QUALITY_GOOD, now-2, true));
        Test.assert(!c.watching && !c.locating && c.count == 1);
        Test.assertEqual("40.71,-74.01", c.data.key);
        Test.assertEqual("40.71", c.params["latitude"]);
        var saved = Settings.load(Source.LOCATION) as Lang.Array;
        Test.assertEqual(now-2, saved[3]);
        c.stop();
        Settings.save(Source.LOCATION, []);
    }
    Settings.save(Source.LOCATION, old);
    return true;
}

(:test)
function testPositionAgeAndTravel(logger) {
    var now = Time.now().value();
    var old = Settings.load(Source.LOCATION);
    PropertyStore.setSetting(Source.FIXED, "");
    var key = MeteoFixture.saveForecast(now);
    var c = new LocationClient();
    Settings.save(Source.LOCATION, [key,key,"",now-240,true]);
    c.fix(Position.QUALITY_LAST_KNOWN, now-300, false);
    c.start(false);
    c.resume();
    Test.assertEqual(key, c.data.key);
    Test.assert(!c.watching && c.count == 0 && !c.savedGps);
    // A more recent fix in a different city invalidates every old section.
    c.fix(Position.QUALITY_LAST_KNOWN, now-100, false);
    c.refresh(false, false);
    Test.assertEqual("47.61,-122.33", c.data.key);
    Test.assert(c.data.current == null && c.data.hours.size() == 0 && c.data.days.size() == 0);
    Test.assertEqual("47.61", c.params["latitude"]);
    Test.assertEqual("-122.33", c.params["longitude"]);
    var saved = Settings.load(Source.LOCATION) as Lang.Array;
    Test.assertEqual(now-100, saved[3]);
    // Request GPS while the phone is fetching. Honor the request even
    // when the active HTTP call fails, and cancel it when the app stops.
    c.refresh(true, true);
    Test.assert(!c.watching && c.locationLabel().equals("GPS queued"));
    c.response(-101, null);
    Test.assert(c.watching && c.locating);
    c.stop();
    Test.assert(!c.watching && !c.locating);
    c.onPosition(c.fix(Position.QUALITY_GOOD, null, true));
    Test.assertEqual(1, c.count);
    Settings.save(Source.LOCATION, old);
    return true;
}

(:test)
function testFallbackAndFixedLocation(logger) {
    var now = Time.now().value();
    var old = Settings.load(Source.LOCATION);
    var key = MeteoFixture.saveForecast(now);
    PropertyStore.setSetting(Source.FIXED, "");
    var cases = [[key,key,"",now], [key,key,"",now-86400,true]];
    for (var i = 0; i < cases.size(); ++i) {
        Settings.save(Source.LOCATION, cases[i]);
        var c = new LocationClient();
        c.start(false);
        c.fix(Position.QUALITY_LAST_KNOWN, now-86400, false);
        c.resume();
        Test.assert(c.savedGps && c.count == 0 && c.data.current != null);
        // Only a verified prior fix can start another forecast unattended.
        Test.assertEqual(i == 0, c.watching);
        if (i == 0) {
            c.gpsTimeout();
            Test.assert(c.error.equals("No GPS fix") && c.count == 0 && c.data.current != null);
        }
        Test.assertEqual(key, c.locationValue());
        // Confirming the same rounded place must renew its actual fix time.
        c.refresh(true, true);
        c.onPosition(c.fix(Position.QUALITY_USABLE, null, true));
        Test.assert(!c.watching && !c.savedGps && c.count == 1);
        var saved = Settings.load(Source.LOCATION) as Lang.Array;
        Test.assert(saved[3] >= now && !WeatherLocation.isFallback(saved, saved[3]));
        c.stop();
    }
    Test.assert(WeatherLocation.read([key,key,"",now-604800,true],now) == null);
    Test.assert(WeatherLocation.read([key,key,"",now+1],now) == null);
    Test.assert(WeatherLocation.read([key,"0,0","",now],now) == null);
    Test.assert(WeatherLocation.read([key,key,"","bad"],now) == null);
    PropertyStore.setSetting(Source.FIXED, "47.61,-122.33");
    var fixed = new LocationClient();
    fixed.fix(Position.QUALITY_GOOD, now, true);
    fixed.start(false);
    fixed.resume();
    Test.assert(!fixed.watching && fixed.data.current == null);
    Test.assertEqual("47.61", fixed.params["latitude"]);
    Test.assertEqual("Fixed location", fixed.locationLabel());
    fixed.stop();
    Settings.save(Source.LOCATION, old);
    PropertyStore.setSetting(Source.FIXED, "");
    return true;
}
