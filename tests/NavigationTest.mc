import Toybox.Test;

(:test)
function testPressurePreference(logger) {
    var app = weatherApp();
    app.restart(true);
    var menu = new WeatherMenu();
    var metric = app.client.data.metric;
    Test.assertEqual(Forecast.MMHG, app.client.data.pressureUnit);
    menu.onMenuItem(:hPa);
    Test.assertEqual(Forecast.HPA, app.client.data.pressureUnit);
    Test.assertEqual(metric, app.client.data.metric);
    Test.assertEqual(1, Settings.read("pressureUnit"));
    menu.onMenuItem(:inHg);
    menu.onMenuItem(:units);
    Test.assertEqual(!metric, app.client.data.metric);
    Test.assertEqual(Forecast.INHG, app.client.data.pressureUnit);
    Test.assertEqual(1016.4, app.client.data.detail(Forecast.PRESSURE));
    app.restart(true);
    Test.assertEqual(Forecast.INHG, app.client.data.pressureUnit);
    Test.assertEqual(!metric, app.client.data.metric);
    menu.onMenuItem(:mmHg);
    Test.assertEqual(0, Settings.read("pressureUnit"));
    Test.assertEqual(Forecast.MMHG, app.client.data.pressureUnit);
    PropertyStore.setSetting("units", 0);
    app.restart(true);
    return true;
}

(:test)
function testWidgetNavigation(logger) {
    Test.assertEqual("RetroWeather", Toybox.WatchUi.loadResource(Rez.Strings.AppName));
    var app = weatherApp();
    app.restart(true);
    var view = new WeatherView(true);
    var delegate = new WeatherDelegate(view);
    Test.assert(app.client.data.demo);

    // Older devices keep the root view in the system widget loop.
    var root = new WeatherView(false);
    Test.assert(!root.turn(-1) && !root.turn(1));
    Test.assertEqual(6, WeatherPage.COUNT);
    Test.assert(delegate.onPreviousPage());
    Test.assertEqual(WeatherPage.PRESSURE, view.page);
    Test.assert(delegate.onPreviousPage());
    Test.assertEqual(WeatherPage.AIR_QUALITY, view.page);
    Test.assert(delegate.onNextPage());
    Test.assertEqual(5, view.page);
    Test.assert(delegate.onNextPage());
    Test.assertEqual(0, view.page);
    Test.assert(delegate.onNextPage());
    Test.assertEqual(1, view.page);
    Test.assert(delegate.onSelect());
    Test.assertEqual(1, view.group);
    Test.assert(delegate.onSelect());
    Test.assertEqual(2, view.group);
    Test.assert(delegate.onSelect());
    Test.assertEqual(0, view.group);
    Test.assert(delegate.onSelect());
    Test.assert(delegate.onNextPage());
    Test.assertEqual(2, view.page);
    Test.assertEqual(0, view.group);
    Test.assert(delegate.onNextPage());
    Test.assertEqual(WeatherPage.TREND, view.page);
    Test.assert(delegate.onNextPage());
    Test.assertEqual(WeatherPage.AIR_QUALITY, view.page);
    Test.assert(delegate.onNextPage());
    Test.assertEqual(WeatherPage.PRESSURE, view.page);
    Test.assertEqual(0, view.group);
    Test.assert(delegate.onNextPage());
    Test.assert(delegate.onNextPage());
    Test.assertEqual(WeatherPage.HOURLY, view.page);
    var hours = app.client.data.hours;
    var expired = app.client.data.displayTime()-4000;
    for (var i = 0; i < 8; ++i) { hours[i][0] = expired; }
    Test.assert(!view.moreHours());
    return true;
}
