import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;

// Keep the object store small. The first three slots are shared by every row.
// All temperatures are Celsius, all speeds km/h. Convert only when drawing.
module Forecast {
    const EPOCH = 0;
    const ICON = 1;
    const TEMP = 2;
    const POP = 3;      // Hourly or daily probability of precipitation
    const SPEED = 4;
    const DIR = 5;      // Wind source in degrees clockwise from north
    const LOW = 4;      // Daily only
    const NIGHT = 5;    // Night icon for compact daily forecasts
    const AIR = 6;      // Optional daily air quality category
    const FEELS = 3;    // Current conditions only
    const HUMIDITY = 6;
    const DEW = 7;
    const UV = 8;
    const PHRASE = 9;
    const PRESSURE = 10;   // hPa
    const VISIBILITY = 11; // km
    const CLOUD_COVER = 12; // percent
    const CURRENT_SIZE = 13;

    // The numeric IDs match the pressureUnit list in Connect IQ settings.
    enum { MMHG, HPA, INHG }

    function number(value) {
        return (value instanceof Lang.Number || value instanceof Lang.Float ||
                value instanceof Lang.Double || value instanceof Lang.Long) ? value : null;
    }

    function bounded(value, lo, hi) {
        var n = number(value);
        return (n != null && n >= lo && n <= hi) ? n : null;
    }

    function field(obj, key) {
        return (obj instanceof Lang.Dictionary) ? obj[key] : null;
    }

    function round(n) {
        return Math.round(n).toNumber();
    }

    function temperature(c, metric) {
        if (c == null) { return null; }
        return round(metric ? c : c * 1.8 + 32);
    }

    function speed(kph, metric) {
        if (kph == null) { return null; }
        return round(metric ? kph : kph / 1.609344);
    }

    function pressureUnitLabel(unit) {
        if (unit == HPA) { return "hPa"; }
        if (unit == INHG) { return "inHg"; }
        return "mmHg";
    }

    function pressureLabel(hpa, unit) {
        if (hpa == null) { return "--"; }
        if (unit == HPA) { return round(hpa).toString(); }
        if (unit == INHG) { return (hpa / 33.86389).format("%.2f"); }
        return round(hpa * 0.7500616).toString();
    }

    function visibilityLabel(km, metric) {
        if (km == null) { return "--"; }
        var distance = metric ? km : km / 1.609344;
        if (distance > 0 && distance < 0.1) { return "<0.1"; }
        if (distance > 0 && distance < 10) { return distance.toFloat().format("%.1f"); }
        return round(distance).toString();
    }

    function compass(degrees) {
        if (degrees == null) { return ""; }
        return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][round(degrees/45.0) % 8];
    }

    function hourLabel(hour, use24) {
        if (use24) { return hour.format("%02d"); }
        return ((hour + 11) % 12 + 1).toString() + (hour < 12 ? "a" : "p");
    }

    function weekday(day) {
        return ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"][day - 1];
    }

    function ageLabel(seconds) {
        if (seconds < 60) { return "Now"; }
        if (seconds < 3600) { return (seconds / 60).toString() + "m ago"; }
        return (seconds / 3600).toString() + "h ago";
    }

    // US AQI categories from the CAMS air quality response.
    function airLabel(index) {
        if (index <= 50) { return "Good"; }
        if (index <= 100) { return "Moderate"; }
        if (index <= 150) { return "Sensitive groups"; }
        if (index <= 200) { return "Unhealthy"; }
        if (index <= 300) { return "Very unhealthy"; }
        return "Hazardous";
    }
}
