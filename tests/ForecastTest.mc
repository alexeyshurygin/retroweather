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

(:test)
function testPressureAndVisibilityUnits(logger) {
    Test.assertEqual("mmHg", Forecast.pressureUnitLabel(Forecast.MMHG));
    Test.assertEqual("hPa", Forecast.pressureUnitLabel(Forecast.HPA));
    Test.assertEqual("inHg", Forecast.pressureUnitLabel(Forecast.INHG));
    Test.assertEqual("760", Forecast.pressureLabel(1013.25, Forecast.MMHG));
    Test.assertEqual("762", Forecast.pressureLabel(1016.4, Forecast.MMHG));
    Test.assertEqual("751", Forecast.pressureLabel(1000.6, Forecast.MMHG));
    Test.assertEqual("1013", Forecast.pressureLabel(1013.25, Forecast.HPA));
    Test.assertEqual("29.92", Forecast.pressureLabel(1013.25, Forecast.INHG));
    Test.assertEqual("1000", Forecast.pressureLabel(999.8, Forecast.HPA));
    Test.assertEqual("--", Forecast.pressureLabel(null, Forecast.MMHG));
    Test.assertEqual("0", Forecast.visibilityLabel(0, true));
    Test.assertEqual("<0.1", Forecast.visibilityLabel(0.05, true));
    Test.assertEqual("0.5", Forecast.visibilityLabel(0.5, true));
    Test.assertEqual("4.0", Forecast.visibilityLabel(4, true));
    Test.assertEqual("1.0", Forecast.visibilityLabel(1.609344, false));
    Test.assertEqual("16", Forecast.visibilityLabel(16.1, true));
    Test.assertEqual("10", Forecast.visibilityLabel(16.1, false));
    Test.assertEqual("--", Forecast.visibilityLabel(null, false));
    return true;
}
