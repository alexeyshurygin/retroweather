using Toybox.Graphics as G;

module Source {
    const NAME = "Weather data";
    const URL = "https://open-meteo.com/";
    const CACHE = "meteo-v1";
    const LOCATION = "meteo-position";
    const FIXED = "coordinates";
    const METEO = true;

    (:amoled, :glance)
    function glanceAttribution() { return null; }

    // The small info control links directly to the data source on touch watches.
    (:amoled)
    function draw(dc, x, y) {
        dc.drawBitmap(x-19, y-19, Toybox.WatchUi.loadResource(Rez.Drawables.Info));
    }

    (:mip)
    function draw(dc, x, y) {
        var r = dc.getHeight()*15/454;
        dc.setColor(0xaaaaaa, G.COLOR_TRANSPARENT);
        dc.setPenWidth(r/7+1);
        dc.drawCircle(x, y, r);
        dc.fillCircle(x, y-r/3, r/8+1);
        dc.drawLine(x, y, x, y+r/2);
        dc.setPenWidth(1);
    }
}
