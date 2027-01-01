// Lab, Bench and the private 935/965 beta only. No persistent writes,
// extra timers or telemetry. Lab reports the 965 glance separately.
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
    var lastPaint;
    var worst = 0;
    var worstPaint = 0;
    var count = 0;
    var merged = 0;

    // The watch can combine several requests into one draw. Time the
    // earliest input that is still waiting for a frame.
    function moved(at) {
        if (press == null) { press = at; }
        else { ++merged; }
    }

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
            lastPaint = after - before;
            if (last > worst) { worst = last; }
            if (lastPaint > worstPaint) { worstPaint = lastPaint; }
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
            menu.addItem("Last draw " + lastPaint, :time);
            menu.addItem("Worst turn " + worst, :time);
            menu.addItem("Worst draw " + worstPaint, :time);
            menu.addItem("Turns " + count, :time);
            if (merged > 0) { menu.addItem("Merged " + merged, :time); }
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

    (:amoled, :glance, :glanceEntry)
    function getGlanceView() { return [new TimingGlance(_started)]; }
}

// The glance and foreground widget run independently. Keep the first
// callback's time visible across redraws, without writing to app storage.
(:amoled, :glance, :glanceEntry)
class TimingGlance extends WeatherGlance {
    private var _start;
    private var _label;

    function initialize(start) {
        WeatherGlance.initialize();
        _start = start;
    }

    function onUpdate(dc as G.Dc) as Void {
        WeatherGlance.onUpdate(dc);
        if (_label == null) { _label = (System.getTimer()-_start).toString() + " ms"; }
        dc.setColor(0xaaaaaa, G.COLOR_TRANSPARENT);
        var font = WatchUi.loadResource(Rez.Fonts.TextTiny);
        dc.drawText(dc.getWidth()/2, dc.getHeight()-dc.getFontHeight(font), font, _label,
            G.TEXT_JUSTIFY_CENTER);
    }
}

class TimingView extends WeatherView {
    function initialize(details) { WeatherView.initialize(details); }
    function onUpdate(dc as G.Dc) as Void {
        var before = System.getTimer();
        WeatherView.onUpdate(dc);
        Timings.drawn(before, System.getTimer());
    }
}

class MeasuredDelegate extends WeatherDelegate {
    private var _target as WeatherView;

    function initialize(view as WeatherView) {
        WeatherDelegate.initialize(view);
        _target = view;
    }

    function onNextPage() as Boolean {
        var t = System.getTimer();
        if (!WeatherDelegate.onNextPage()) { return false; }
        Timings.moved(t);
        return true;
    }

    function onPreviousPage() as Boolean {
        var t = System.getTimer();
        if (!WeatherDelegate.onPreviousPage()) { return false; }
        Timings.moved(t);
        return true;
    }

    function onSelect() as Boolean {
        var t = System.getTimer();
        var group = _target.group;
        var result = WeatherDelegate.onSelect();
        if (result && (!_target.interactive || group != _target.group)) { Timings.moved(t); }
        return result;
    }
}

class TimingDelegate extends MeasuredDelegate {
    function initialize(view as WeatherView) { MeasuredDelegate.initialize(view); }
    function createMenu() { return Timings.menu(); }
}
