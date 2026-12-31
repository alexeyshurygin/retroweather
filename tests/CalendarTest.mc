import Toybox.Test;
import Toybox.Time;

(:test)
function testPreviewAndCalendar(logger) {
    var data = new WeatherStore();
    var now = Time.now().value();
    data.preview(now);
    Test.assert(data.demo);
    Test.assertEqual(1016.4, data.detail(Forecast.PRESSURE));
    Test.assertEqual(16.1, data.detail(Forecast.VISIBILITY));
    Test.assertEqual(35, data.detail(Forecast.CLOUD_COVER));
    Test.assertEqual(12, data.hours.size());
    Test.assertEqual(5, data.days.size());
    Test.assertEqual(0, data.firstHour(now));
    Test.assertEqual(0, data.today(now));
    Test.assertEqual(1, data.today(Time.today().value()+129600));
    Test.assertEqual(12, data.firstHour(now+86400));
    return true;
}

(:test)
function testLegacyPressureCache(logger) {
    var now = Time.now().value();
    var old = [now, 3, 23, 24, 16, 225, 63, 16, 3, "Partly sunny"];
    Settings.save(Source.CACHE, ["old", [now,0,0], old, [], []]);
    var data = new WeatherStore();
    data.selectLocation("old", "", now);
    Test.assertEqual(23, data.current[Forecast.TEMP]);
    Test.assert(data.needs(0, now));
    Test.assert(data.detail(Forecast.PRESSURE) == null);
    Test.assert(data.detail(Forecast.VISIBILITY) == null);
    Test.assert(data.detail(Forecast.CLOUD_COVER) == null);
    Test.assert(!data.accept(0, [now,3,23,24,16,225,63,16,3,"Clear",1013], now));
    Test.assert(!data.accept(0, [now,3,23,24,16,225,63,16,3,"Clear","bad",0,0], now));
    Test.assert(data.accept(0, [now,3,23,24,16,225,63,16,3,"Clear",1013,0,0], now));
    Test.assert(!data.needs(0, now));
    data.persist();
    var fresh = new WeatherStore();
    fresh.selectLocation("old", "", now+10);
    Test.assertEqual(1013, fresh.detail(Forecast.PRESSURE));
    Test.assertEqual(0, fresh.detail(Forecast.VISIBILITY));
    Test.assertEqual(0, fresh.detail(Forecast.CLOUD_COVER));
    fresh.selectLocation("other", "", now+10);
    Test.assert(fresh.detail(Forecast.PRESSURE) == null);
    return true;
}
