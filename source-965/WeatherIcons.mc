import Toybox.WatchUi;

// The 965 uses the same artwork as WeatherArt, rasterized to the two
// common sizes by the resource compiler. Each draw loads just one symbol.
module WeatherIcons {
    function draw(dc, x, y, r, code) {
        var id = r == 42 ? Rez.Drawables.Loading : symbol(code, r == 35);
        if (id == null || r == 19) {
            WeatherArt.vectorIcon(dc, x, y, r, code);
            return;
        }
        var image = WatchUi.loadResource(id);
        var half = image.getWidth()/2;
        dc.drawBitmap(x-half, y-half, image);
    }

    function symbol(code, large) {
        switch (code) {
            case 1: case 2: case 30:
                return large ? Rez.Drawables.CurrentSun : Rez.Drawables.ForecastSun;
            case 3: case 4: case 6:
                return large ? Rez.Drawables.CurrentPartlySunny : Rez.Drawables.ForecastPartlySunny;
            case 5:
                return large ? Rez.Drawables.CurrentHazySun : Rez.Drawables.ForecastHazySun;
            case 7: case 8: case 9: case 10: case 27: case 28: case 38:
                return large ? Rez.Drawables.CurrentCloud : Rez.Drawables.ForecastCloud;
            case 11: case 32:
                return large ? Rez.Drawables.CurrentFog : Rez.Drawables.ForecastFog;
            case 12: case 18: case 26:
                return large ? Rez.Drawables.CurrentRain : Rez.Drawables.ForecastRain;
            case 13: case 14:
                return large ? Rez.Drawables.CurrentSunShower : Rez.Drawables.ForecastSunShower;
            case 15:
                return large ? Rez.Drawables.CurrentStorm : Rez.Drawables.ForecastStorm;
            case 16: case 17:
                return large ? Rez.Drawables.CurrentSunStorm : Rez.Drawables.ForecastSunStorm;
            case 19: case 22: case 24: case 25: case 29: case 31:
                return large ? Rez.Drawables.CurrentSnow : Rez.Drawables.ForecastSnow;
            case 20: case 21: case 23:
                return large ? Rez.Drawables.CurrentSunSnow : Rez.Drawables.ForecastSunSnow;
            case 33: case 34:
                return large ? Rez.Drawables.CurrentMoon : Rez.Drawables.ForecastMoon;
            case 35: case 36:
                return large ? Rez.Drawables.CurrentPartlyClear : Rez.Drawables.ForecastPartlyClear;
            case 37:
                return large ? Rez.Drawables.CurrentNightFog : Rez.Drawables.ForecastNightFog;
            case 39: case 40:
                return large ? Rez.Drawables.CurrentNightShower : Rez.Drawables.ForecastNightShower;
            case 41: case 42:
                return large ? Rez.Drawables.CurrentNightStorm : Rez.Drawables.ForecastNightStorm;
            case 43: case 44:
                return large ? Rez.Drawables.CurrentNightSnow : Rez.Drawables.ForecastNightSnow;
        }
        return null;
    }
}
