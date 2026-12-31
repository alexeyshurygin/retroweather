import Toybox.Test;

(:test)
function testUnits(logger) {
    Test.assertEqual(32, Forecast.temperature(0, false));
    Test.assertEqual(-40, Forecast.temperature(-40, false));
    Test.assertEqual(10, Forecast.speed(16.09344, false));
    Test.assertEqual("N", Forecast.compass(359));
    Test.assertEqual("SW", Forecast.compass(225));
    Test.assert(Forecast.temperature(null, false) == null);
    Test.assertEqual("12a", Forecast.hourLabel(0, false));
    Test.assertEqual("12p", Forecast.hourLabel(12, false));
    Test.assertEqual("00", Forecast.hourLabel(0, true));
    Test.assertEqual("23", Forecast.hourLabel(23, true));
    Test.assertEqual("Sun", Forecast.weekday(1));
    return true;
}
