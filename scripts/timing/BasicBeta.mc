// One manifest entry for the entire beta. Keep the original widget on
// the smaller models without compiling in the timing code.
class BetaApp extends WeatherApp {
    function initialize() { WeatherApp.initialize(); }
}
