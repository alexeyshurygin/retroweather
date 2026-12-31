import Toybox.Application;
import Toybox.Lang;
import Toybox.System;

module Settings {
    function read(key) {
        return PropertyStore.read(key);
    }

    function text(key) {
        var value = read(key);
        return value instanceof Lang.String ? value : "";
    }

    function load(key) {
        return PropertyStore.load(key);
    }

    function save(key, value) {
        // A full object store must not prevent a live reading from rendering.
        try {
            PropertyStore.write(key, value);
            return true;
        } catch (ex) {
            return false;
        }
    }

    function metric() {
        var units = read("units");
        if (units == 1 || units == 2) { return units == 1; }
        return System.getDeviceSettings().temperatureUnits == System.UNIT_METRIC;
    }
}
