using Toybox.Graphics as G;

(:glance)
module Source {
    const NAME = "Open-Meteo";
    const URL = "https://open-meteo.com/";
    const CACHE = "meteo-v1";
    const LOCATION = "meteo-position";
    const FIXED = "coordinates";
    const METEO = true;

    (:amoled)
    function configured() { return true; }

    function draw(dc, x, y) {
        dc.setColor(0xaaaaaa, G.COLOR_TRANSPARENT);
        dc.drawText(x, y, G.FONT_XTINY, NAME, G.TEXT_JUSTIFY_CENTER | G.TEXT_JUSTIFY_VCENTER);
    }
}
