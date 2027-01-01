// Only lab and benchmark builds include this file. No log files or
// persistent writes. Results are available in the watch's widget menu.
using Toybox.Graphics as G;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

module Timings {
    var start;
    var first;
    var paint;
    var source;
    var reading;
    var press;
    var last;
    var worst = 0;
    var count = 0;

    function drawn(before, after) {
        var data = weatherApp().client.data;
        if (first == null) {
            first = after - start;
            paint = after - before;
            source = data.demo ? "Demo" : (data.current == null ? "Empty" : "Saved");
        }
        if (reading == null && data.current != null) { reading = after - start; }
        if (press != null) {
            last = after - press;
            if (last > worst) { worst = last; }
            ++count;
            press = null;
        }
    }

    function menu() {
        var menu = new WatchUi.Menu();
        menu.setTitle("Timings (ms)");
        menu.addItem(source + " open " + first, :time);
        menu.addItem("First draw " + paint, :time);
        if (reading != null) { menu.addItem("Weather " + reading, :time); }
        if (last != null) {
            menu.addItem("Last turn " + last, :time);
            menu.addItem("Worst turn " + worst, :time);
            menu.addItem("Turns " + count, :time);
        }
        return menu;
    }
}

class TimingApp extends WeatherApp {
    var _started;

    function initialize() {
        _started = System.getTimer();
        WeatherApp.initialize();
    }

    function screen(details) {
        // The glance process cannot access foreground-only variables.
        Timings.start = _started;
        var view = new TimingView(details);
        return [view, new TimingDelegate(view)];
    }

    (:amoled, :glance)
    function getGlanceView() { return [new WeatherGlance()]; }
}

(:mip)
class TimingView extends WeatherView {
    function initialize(details) { WeatherView.initialize(details); }
    function onUpdate(dc as G.Dc) as Void {
        var before = System.getTimer();
        WeatherView.onUpdate(dc);
        Timings.drawn(before, System.getTimer());
    }
}

(:amoled)
class TimingView extends FastWeatherView {
    function initialize(details) { FastWeatherView.initialize(details); }
    function onUpdate(dc as G.Dc) as Void {
        var before = System.getTimer();
        FastWeatherView.onUpdate(dc);
        Timings.drawn(before, System.getTimer());
    }
}

class TimingDelegate extends WeatherDelegate {
    private var _target as WeatherView;

    function initialize(view as WeatherView) {
        WeatherDelegate.initialize(view);
        _target = view;
    }

    function createMenu() { return Timings.menu(); }

    function onNextPage() as Boolean {
        var t = System.getTimer();
        if (!WeatherDelegate.onNextPage()) { return false; }
        Timings.press = t;
        return true;
    }

    function onPreviousPage() as Boolean {
        var t = System.getTimer();
        if (!WeatherDelegate.onPreviousPage()) { return false; }
        Timings.press = t;
        return true;
    }

    function onSelect() as Boolean {
        var t = System.getTimer();
        var group = _target.group;
        var result = WeatherDelegate.onSelect();
        if (result && (!_target.interactive || group != _target.group)) { Timings.press = t; }
        return result;
    }
}
