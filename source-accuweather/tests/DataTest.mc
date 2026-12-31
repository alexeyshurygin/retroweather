import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;

(:test)
module Fixtures {
    function sampleObservation() {
        return [{
            "EpochTime"=>Time.now().value(), "WeatherIcon"=>3, "WeatherText"=>"Partly sunny",
            "Temperature"=>{"Metric"=>{"Value"=>23.5, "Unit"=>"C"}},
            "RealFeelTemperature"=>{"Metric"=>{"Value"=>25}},
            "Pressure"=>{"Metric"=>{"Value"=>1016.4,"Unit"=>"mb"}},
            "Visibility"=>{"Metric"=>{"Value"=>16.1,"Unit"=>"km"}}, "CloudCover"=>0,
            "RelativeHumidity"=>70, "DewPoint"=>{"Metric"=>{"Value"=>12}},
            "Wind"=>{"Speed"=>{"Metric"=>{"Value"=>16.1,"Unit"=>"km/h"}},
                     "Direction"=>{"Degrees"=>225}}, "UVIndex"=>3
        }];
    }

    function sampleHours() {
        return [
            {"EpochDateTime"=>1750683600, "WeatherIcon"=>12, "Temperature"=>{"Value"=>68, "Unit"=>"F"},
                "PrecipitationProbability"=>55, "Wind"=>{"Speed"=>{"Value"=>10, "Unit"=>"mi/h"},
                "Direction"=>{"Degrees"=>270}}},
            {"EpochDateTime"=>1750687200, "WeatherIcon"=>7, "Temperature"=>{"Value"=>18},
                "PrecipitationProbability"=>0}
        ];
    }

    function sampleDays() {
        return {"DailyForecasts"=>[
            {"EpochDate"=>1750680000, "Temperature"=>{"Maximum"=>{"Value"=>27}, "Minimum"=>{"Value"=>15}},
                "AirAndPollen"=>[{"Name"=>"Tree","Category"=>"High"},{"Name"=>"AirQuality","Category"=>"Good"}],
                "Day"=>{"Icon"=>1,"PrecipitationProbability"=>5}, "Night"=>{"Icon"=>33}},
            {"EpochDate"=>1750766400, "Temperature"=>{"Maximum"=>{"Value"=>24}, "Minimum"=>{"Value"=>14}},
                "Day"=>{"Icon"=>12,"HasPrecipitation"=>true}, "Night"=>{"Icon"=>38}}
        ]};
    }
}

(:test)
function testCurrentConditions(logger) {
    var row = AccuWeather.current(Fixtures.sampleObservation()) as Lang.Array;
    Test.assertEqual(23.5, row[Forecast.TEMP]);
    Test.assertEqual(25, row[Forecast.FEELS]);
    Test.assertEqual(70, row[Forecast.HUMIDITY]);
    Test.assertEqual(12, row[Forecast.DEW]);
    Test.assertEqual(3, row[Forecast.UV]);
    Test.assertEqual("SW", Forecast.compass(row[Forecast.DIR]));
    Test.assertEqual(10, Forecast.speed(row[Forecast.SPEED], false));
    Test.assertEqual("Partly sunny", row[Forecast.PHRASE]);
    Test.assertEqual(1016.4, row[Forecast.PRESSURE]);
    Test.assertEqual(16.1, row[Forecast.VISIBILITY]);
    Test.assertEqual(0, row[Forecast.CLOUD_COVER]);
    return true;
}

(:test)
function testHourlyAndDaily(logger) {
    var hours = AccuWeather.hours(Fixtures.sampleHours()) as Lang.Array<Lang.Array>;
    Test.assertEqual(2, hours.size());
    Test.assertEqual(20, Forecast.temperature(hours[0][Forecast.TEMP], true));
    Test.assertEqual(55, hours[0][Forecast.POP]);
    Test.assertEqual(16, Forecast.speed(hours[0][Forecast.SPEED], true));
    Test.assertEqual(0, hours[1][Forecast.POP]);
    Test.assert(hours[1][Forecast.SPEED] == null);
    var days = AccuWeather.days(Fixtures.sampleDays()) as Lang.Array<Lang.Array>;
    Test.assertEqual(2, days.size());
    Test.assertEqual(27, days[0][Forecast.TEMP]);
    Test.assertEqual(15, days[0][Forecast.LOW]);
    Test.assertEqual(5, days[0][Forecast.POP]);
    Test.assertEqual("Good", days[0][Forecast.AIR]);
    Test.assert(days[1][Forecast.AIR] == null);
    Test.assert(days[1][Forecast.POP] == null);
    Test.assertEqual(38, days[1][Forecast.NIGHT]);
    return true;
}

(:test)
function testMalformedData(logger) {
    Test.assert(AccuWeather.current([]) == null);
    Test.assert(AccuWeather.current([{}]) == null);
    Test.assert(AccuWeather.current([null]) == null);
    Test.assert(AccuWeather.current({"status"=>401}) == null);
    Test.assert(AccuWeather.hours([null, "bad", {}]) == null);
    Test.assert(AccuWeather.days({"DailyForecasts"=>[{}, false]}) == null);
    var clipped = AccuWeather.current([{"EpochTime"=>1750680000, "Temperature"=>{"Metric"=>{"Value"=>0}},
                        "RelativeHumidity"=>112, "UVIndex"=>-1, "WeatherIcon"=>98}]) as Lang.Array;
    Test.assertEqual(0, clipped[Forecast.TEMP]);
    Test.assertEqual(0, clipped[Forecast.ICON]);
    Test.assert(clipped[Forecast.HUMIDITY] == null && clipped[Forecast.UV] == null);
    Test.assert(clipped[Forecast.PRESSURE] == null && clipped[Forecast.VISIBILITY] == null);
    Test.assert(clipped[Forecast.CLOUD_COVER] == null);
    return true;
}

(:test)
function testOrderingAndLimits(logger) {
    var rows = Fixtures.sampleHours() as Lang.Array;
    rows.add(rows[0]);
    rows.add(null);
    for (var i = 0; i < 15; ++i) {
        rows.add({"EpochDateTime"=>1750690800+i*3600, "Temperature"=>{"Value"=>2}});
    }
    var result = AccuWeather.hours(rows) as Lang.Array<Lang.Array>;
    Test.assertEqual(12, result.size());
    Test.assertEqual(1750690800, result[2][Forecast.EPOCH]);
    return true;
}

(:test)
function testRefreshWindowsAndCache(logger) {
    var data = new WeatherStore();
    var now = Time.today().value()+43200;
    data.selectLocation("cache-test", "Home", now);
    var reading = AccuWeather.current(Fixtures.sampleObservation()) as Lang.Array;
    reading[Forecast.EPOCH] = now;
    Test.assert(data.accept(0, reading, now));
    Test.assert(!data.accept(0, reading, now+86400));
    Test.assert(!data.accept(0, reading, now-3601));
    Test.assert(!data.accept(0, [null,3,23,1,2,3,4,5,6,7], now));
    Test.assert(data.accept(1, AccuWeather.days(Fixtures.sampleDays()), now));
    Test.assert(data.accept(2, AccuWeather.hours(Fixtures.sampleHours()), now));
    Test.assert(!data.accept(1, [], now+10));
    Test.assert(!data.accept(2, [[1,2]], now+10));
    Test.assertEqual(2, data.days.size());
    Test.assert(!data.needs(0, now+1199));
    Test.assert(data.needs(0, now+1200));
    Test.assert(!data.needs(2, now+3599));
    Test.assert(data.needs(2, now+3600));
    Test.assert(!data.needs(1, now+10799));
    Test.assert(data.needs(1, now+10800));
    Test.assert(data.needs(1, now-120));
    data.persist();
    var restored = new WeatherStore();
    restored.selectLocation("cache-test", "Home", now+60);
    Test.assertEqual(2, restored.hours.size());
    Test.assertEqual(2, restored.days.size());
    Test.assertEqual(1, restored.firstHour(1750687200));
    restored.selectLocation("elsewhere", "Other", now+60);
    Test.assert(restored.current == null && restored.hours.size() == 0 && restored.days.size() == 0);
    restored.selectLocation("cache-test", "Home", now+86400);
    Test.assert(restored.current == null && restored.hours.size() == 0);
    return true;
}
