// Exercise the same delegate and view as RetroWeather Lab on either target.
// Seed before starting the clock. A non-coordinate key keeps the fixture
// offline even if the hour rolls over while the simulator is starting.
using Toybox.Graphics as G;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

class BenchmarkApp extends TimingApp {
    private var _timer;
    private var _buttons;
    private var _step = -1;
    private var _expected = 0;
    private var _due;
    private var _fast = 0;
    private var _slowest = 0;
    private var _lag = 0;

    function initialize() {
        TimingApp.initialize();
        var now = Time.now().value();
        var sample = new WeatherStore();
        sample.preview(now);
        sample.current[Forecast.ICON] = 7;
        sample.current[Forecast.PHRASE] = "Overcast";
        sample.key = "benchmark";
        sample.offset = 0;
        sample.demo = false;
        for (var i = 0; i < sample.days.size(); ++i) {
            sample.days[i][0] = now-now%86400+i*86400;
        }
        sample.persist();
        _timer = new Timer.Timer();
        _started = System.getTimer();
    }

    function screen(details) {
        var pair = TimingApp.screen(details) as Lang.Array;
        _buttons = pair[1];
        if (_step < 0) { waitForFrame(400); }
        return pair;
    }

    private function waitForFrame(delay) {
        _due = System.getTimer()+delay;
        _timer.start(method(:tick), delay, false);
    }

    function tick() as Void {
        var late = System.getTimer()-_due;
        // A slow display can deliver its callback after the next timer.
        // Keep the original input timestamp and never skip a missing frame.
        if ((Timings.first == null || Timings.count < _expected) && late < 2000) {
            _timer.start(method(:tick), 50, false);
            return;
        }
        if (Timings.first == null || !Timings.source.equals("Saved") || Timings.count != _expected ||
            client.data.hours.size() != 12 || client.data.days.size() != 5 || client.busy ||
            client.pending || client.error.length() != 0) {
            report(false);
            return;
        }
        if (_step < 0) {
            System.println("Cached open " + Timings.first + " ms, first draw " + Timings.paint + " ms");
            _step = 0;
            if (!client.data.interactive) {
                ++_expected;
                _buttons.onSelect();
                waitForFrame(400);
                return;
            }
        } else {
            var name = _step == 0 ? "START" : (_step <= 6 ? "Next" : "Previous");
            System.println(name + " " + Timings.last + " ms, timer delay " + late + " ms");
            if (_step > 0) {
                if (Timings.last < 10) { ++_fast; }
                if (Timings.last > _slowest) { _slowest = Timings.last; }
                if (late > _lag) { _lag = late; }
            }
        }
        if (_step == 12) {
            report(true);
            return;
        }
        ++_expected;
        ++_step;
        if (_step <= 6) { _buttons.onNextPage(); }
        else { _buttons.onPreviousPage(); }
        waitForFrame(_step <= 6 ? 250 : 75);
    }

    private function report(valid) {
        var summary = new BenchmarkReport(valid, _fast, _slowest, _lag);
        WatchUi.switchToView(summary, new WatchUi.BehaviorDelegate(), WatchUi.SLIDE_IMMEDIATE);
    }
}

class BenchmarkReport extends WatchUi.View {
    private var _lines as Lang.Array<Lang.String>;
    private var _result;

    function initialize(valid, fast, slowest, lag) {
        View.initialize();
        if (valid) {
            _lines = ["Cached " + Timings.first + " ms", "Draw " + Timings.paint + " ms",
                      "Under 10 ms  " + fast + "/12", "Worst turn " + slowest + " ms",
                      "Lag " + lag + " ms"];
            _result = "Benchmark complete";
        } else {
            _lines = ["", "Run interrupted", "Reopen to retry", "", ""];
            _result = "Invalid fixture or incomplete screen update";
        }
    }

    function onUpdate(dc as G.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.setColor(G.COLOR_WHITE, G.COLOR_BLACK);
        dc.clear();
        for (var i = 0; i < _lines.size(); ++i) {
            var line = _lines[i];
            var font = dc.getTextWidthInPixels(line, G.FONT_SMALL) <= w*3/4 ? G.FONT_SMALL : G.FONT_XTINY;
            dc.setColor(i == 2 ? 0x00aaff : G.COLOR_WHITE, G.COLOR_TRANSPARENT);
            dc.drawText(w/2, h*(i+1)/6, font, line, G.TEXT_JUSTIFY_CENTER | G.TEXT_JUSTIFY_VCENTER);
        }
        if (_result != null) {
            System.println(_result);
            _result = null;
        }
    }
}
