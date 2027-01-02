import Toybox.Lang;

// Only a recent, dated position can replace the widget's own last fix.
// Keep the fallback separate from the age of the weather observation.
(:glance)
module WeatherLocation {
    const RECENT = 3600;
    const RETAIN = 604800;

    function read(saved, now) as Lang.Array? {
        if (saved instanceof Lang.Array &&
            (saved.size() == 4 || (saved.size() == 5 && saved[4] == true)) &&
            saved[0] instanceof Lang.String && saved[0].length() > 0 &&
            saved[1] instanceof Lang.String && saved[1].length() > 0 &&
            (!Source.METEO || saved[0].equals(saved[1])) &&
            saved[2] instanceof Lang.String && saved[3] instanceof Lang.Number &&
            saved[3] <= now && saved[3] > now-RETAIN) { return saved; }
        return null;
    }

    function isFallback(saved as Lang.Array, now) {
        // In the old four-field record the timestamp meant "written at".
        // It may be much newer than the fix that supplied the coordinates.
        return saved.size() == 4 || now-saved[3] >= RECENT;
    }
}
