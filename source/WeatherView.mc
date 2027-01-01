using Toybox.Graphics as G;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

module WeatherPage {
    enum { NOW, HOURLY, DAILY, TREND, AIR_QUALITY, PRESSURE, COUNT }
}

// Layout coordinates are in the 965's 454-pixel space. The two axes scale
// independently for the 215 x 180 watches with flat top and bottom edges.
class WeatherView extends WatchUi.View {
    const CENTER = G.TEXT_JUSTIFY_CENTER | G.TEXT_JUSTIFY_VCENTER;
    const WHITE = 0xffffff;
    const BLUE = 0x00aaff;
    const GOLD = 0xffb638;
    const GRAY = 0xaaaaaa;
    var page = WeatherPage.NOW;
    var interactive = false;
    var group = 0;
    private var _w = 240;
    private var _h = 240;
    private var _time = 0;
    private var _sourceVisible = false;
    const INFO_X = 332;
    const INFO_Y = 389;

    function initialize(details) {
        View.initialize();
        interactive = details;
    }

    function turn(delta) as Boolean {
        if (!interactive || weatherApp().client.missingKey) { return false; }
        page = (page + delta + WeatherPage.COUNT) % WeatherPage.COUNT;
        group = 0;
        WatchUi.requestUpdate();
        return true;
    }

    function moreHours() as Boolean {
        var data = weatherApp().client.data;
        data.completeForecast();
        var count = data.hours.size() - data.firstHour(data.displayTime());
        if (count <= 4) { return false; }
        group = ((group+1)*4 < count) ? group+1 : 0;
        WatchUi.requestUpdate();
        return true;
    }

    function onSource(x, y) as Boolean {
        if (!_sourceVisible) { return false; }
        if (Source.METEO) {
            return (x-sx(INFO_X)).abs() <= sx(32) && (y-sy(INFO_Y)).abs() <= sy(32);
        }
        return y >= sy(375) && x >= _w/5 && x <= _w*4/5;
    }

    private function sx(n) { return n * _w / 454; }
    private function sy(n) { return n * _h / 454; }

    (:amoled)
    private function textFace(font, text, digits) {
        if (!digits && page == WeatherPage.NOW) { return WeatherFonts.overview(font, text); }
        return WeatherFonts.face(font, text, digits);
    }

    (:mip)
    private function textFace(font, text, digits) {
        return font;
    }

    // Width limits matter most for negative temperatures and three-digit F.
    private function label(dc, x, y, font, text, color, limit) {
        if (text == null) { text = "--"; }
        var face = textFace(font, text, false);
        var width = dc.getTextWidthInPixels(text, face);
        if (width > limit && font != G.FONT_XTINY) {
            face = textFace(G.FONT_XTINY, text, false);
            width = dc.getTextWidthInPixels(text, face);
        }
        if (width > limit) {
            while (text.length() > 1 && dc.getTextWidthInPixels(text + "..", face) > limit) {
                text = text.substring(0, text.length() - 1);
            }
            text += "..";
        }
        WeatherArt.ink(dc, color);
        dc.drawText(x, sy(y), face, text, CENTER);
    }

    private function centered(dc, y, font, text, color, maxWidth) {
        label(dc, _w/2, y, font, text, color, sx(maxWidth));
    }

    // Some built-in number fonts have no minus sign or degree character.
    private function number(dc, x, y, font, n, degree, limit) {
        if (n == null) {
            label(dc, x, y, G.FONT_SMALL, "--", GRAY, limit);
            return;
        }
        if (_w >= 400) {
            if (font == G.FONT_NUMBER_MILD) { font = degree ? G.FONT_MEDIUM : G.FONT_LARGE; }
            else if (font == G.FONT_NUMBER_MEDIUM) { font = G.FONT_NUMBER_MILD; }
        } else if (_h < 200 && font == G.FONT_NUMBER_MEDIUM) {
            font = G.FONT_NUMBER_MILD;
        }
        var text = n.abs().toString();
        // On the 965, two wide digits plus the degree mark exceed the
        // 166px field. Three medium digits also exceed the 210px field.
        // Avoid decoding a larger font just to reject it on the first draw.
        if (_w == 454 && font == G.FONT_NUMBER_HOT && degree && text.length() > 1) {
            font = text.length() == 2 ? G.FONT_NUMBER_MEDIUM : G.FONT_NUMBER_MILD;
        }
        var face;
        var h;
        var r;
        var sign;
        var width;
        var suffix;
        do {
            face = textFace(font, text, true);
            h = dc.getFontHeight(face);
            r = h / 13 + 1;
            sign = n < 0 ? h/4 : 0;
            suffix = degree ? 3*r+1 : 0;
            width = dc.getTextWidthInPixels(text, face);
            if (width + sign + suffix <= limit || font == G.FONT_XTINY) { break; }
            if (font == G.FONT_NUMBER_HOT) { font = G.FONT_NUMBER_MEDIUM; }
            else if (font == G.FONT_NUMBER_MEDIUM) { font = G.FONT_NUMBER_MILD; }
            else if (font == G.FONT_LARGE || font == G.FONT_MEDIUM) { font = G.FONT_SMALL; }
            else { font = G.FONT_XTINY; }
        } while (true);
        var left = x - (width+sign+suffix)/2;
        var cy = sy(y);
        WeatherArt.ink(dc, WHITE);
        dc.drawText(left+sign, cy, face, text, G.TEXT_JUSTIFY_LEFT | G.TEXT_JUSTIFY_VCENTER);
        if (n < 0 || degree) {
            dc.setPenWidth(h/30+1);
            if (n < 0) { dc.drawLine(left, cy, left+sign-2, cy); }
            if (degree) { degreeMark(dc, left+sign+width+r+1, cy-h/4, r, h); }
            dc.setPenWidth(1);
        }
    }

    (:amoled)
    private function degreeMark(dc, x, y, r, h) {
        // Use the same radius and stroke width as the native circle.
        switch (h) {
            case 61: dc.drawBitmap(x-8, y-8, WatchUi.loadResource(Rez.Drawables.Degree)); break;
            case 103: dc.drawBitmap(x-12, y-12, WatchUi.loadResource(Rez.Drawables.Degree8)); break;
            case 128: dc.drawBitmap(x-15, y-15, WatchUi.loadResource(Rez.Drawables.Degree10)); break;
            case 152: dc.drawBitmap(x-18, y-18, WatchUi.loadResource(Rez.Drawables.Degree12)); break;
            default: dc.drawCircle(x, y, r);
        }
    }

    (:mip)
    private function degreeMark(dc, x, y, r, h) {
        dc.drawCircle(x, y, r);
    }

    private function percent(value) {
        return value == null ? "--" : Forecast.round(value).toString() + "%";
    }

    function onUpdate(dc as G.Dc) as Void {
        render(dc);
        var client = weatherApp().client;
        if (client.pending) { client.afterPaint(); }
    }

    function render(dc) as Void {
        _w = dc.getWidth();
        _h = dc.getHeight();
        var client = weatherApp().client;
        var data = client.data;
        if (page != WeatherPage.NOW) { data.completeForecast(); }
        _time = data.displayTime();
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }
        _sourceVisible = false;
        var section = page == WeatherPage.DAILY ? 1 :
            (page == WeatherPage.HOURLY || page == WeatherPage.TREND ? 2 : 0);
        var first = section == 2 ? data.firstHour(_time) : 0;
        var empty = client.missingKey || data.stamps[section] == 0 ||
            (section == 0 && data.current == null) ||
            (section == 2 && first == data.hours.size());
        // The 965 sky already covers every pixel of a populated Now page.
        if (empty || page != WeatherPage.NOW || _w < 400) {
            dc.setColor(WHITE, G.COLOR_BLACK);
            dc.clear();
        }
        if (empty) {
            message(dc, client);
            return;
        }
        if (page == WeatherPage.NOW) {
            overview(dc, data, client);
        } else if (page == WeatherPage.AIR_QUALITY) {
            conditions(dc, data);
        } else if (page == WeatherPage.PRESSURE) {
            pressure(dc, data);
        } else if (page == WeatherPage.TREND) {
            trend(dc, data, first);
        } else {
            columns(dc, data, page == WeatherPage.DAILY, first);
        }
        if (data.demo) {
            centered(dc, 399, G.FONT_XTINY, "Demo", GRAY, 194);
        } else if (!Source.METEO) {
            _sourceVisible = true;
            Source.draw(dc, _w/2, sy(399));
        } else if (data.touch) {
            _sourceVisible = true;
            Source.draw(dc, sx(INFO_X), sy(INFO_Y));
        }
    }

    private function message(dc, client as WeatherClient) {
        WeatherArt.icon(dc, _w/2, sy(92), sy(42), 3);
        var title = WatchUi.loadResource(Rez.Strings.AppName) as Lang.String;
        var body = client.status;
        var action = "";
        if (client.missingKey) {
            body = "Set API key";
            action = "START for demo";
        } else if (!client.busy && !client.pending) {
            body = client.error.length() > 0 ? client.error : "No forecast";
            action = "MENU to retry";
        } else if (client.locating) {
            action = "Go outdoors";
        }
        centered(dc, 184, G.FONT_MEDIUM, title, WHITE, 366);
        centered(dc, 247, G.FONT_SMALL, body, BLUE, 405);
        centered(dc, 315, G.FONT_XTINY, action, GRAY, 342);
    }

    private function overview(dc, data as WeatherStore, client as WeatherClient) {
        var row = data.current as Lang.Array;
        var icon = row[Forecast.ICON];
        WeatherArt.sky(dc, icon);
        var temp = Forecast.temperature(row[Forecast.TEMP], data.metric);
        var wide = temp >= 100 || temp < 0;
        WeatherArt.icon(dc, sx(wide ? 112 : 137), sy(94), sy(35), icon);
        number(dc, sx(268), 95, G.FONT_NUMBER_HOT, temp, true, sx(wide ? 210 : 166));
        var feels = Forecast.temperature(row[Forecast.FEELS], data.metric);
        var caption = feels == null ? row[Forecast.PHRASE] : "Feels Like " + feels.toString() + "°";
        centered(dc, 169, G.FONT_SMALL, caption, WHITE, 388);

        var day = data.today(_time);
        var hi = null;
        var lo = null;
        if (day >= 0) {
            hi = Forecast.temperature(data.days[day][Forecast.TEMP], data.metric);
            lo = Forecast.temperature(data.days[day][Forecast.LOW], data.metric);
        }
        number(dc, _w/2, 231, G.FONT_NUMBER_MILD, hi, false, sx(107));
        WeatherArt.ink(dc, WHITE);
        dc.drawLine(sx(186), sy(261), sx(268), sy(261));
        number(dc, _w/2, 292, G.FONT_NUMBER_MILD, lo, false, sx(107));

        var hour = data.firstHour(_time);
        var pop = hour < data.hours.size() ? data.hours[hour][Forecast.POP] : null;
        WeatherArt.droplet(dc, sx(100), sy(234), sy(18));
        label(dc, sx(100), 291, G.FONT_SMALL, percent(pop), WHITE, sx(122));
        var deg = row[Forecast.DIR];
        var wind = Forecast.speed(row[Forecast.SPEED], data.metric);
        WeatherArt.arrow(dc, sx(351), sy(234), sy(20), deg);
        var windText = wind == null ? "--" : Forecast.compass(deg) + " " + wind.toString();
        label(dc, sx(351), 291, G.FONT_XTINY, windText, WHITE, sx(129));

        var age = _time-row[Forecast.EPOCH];
        var tag = Forecast.ageLabel(age);
        if (data.demo) { tag = "Now"; }
        else if (client.busy && client.status.length() > 0) { tag = client.status; }
        else if (client.error.length() > 0) {
            tag = age < 1200 ? client.error : "Saved " + tag;
        }
        else if (data.place.length() > 0 && age < 3600) { tag = data.place; }
        else if (age < 1200) { tag = "Now"; }
        centered(dc, 350, G.FONT_XTINY, tag, age >= 3600 || client.error.length() > 0 ? GOLD : WHITE, 299);
    }

    private function heading(dc, data as WeatherStore, title, section) {
        var stale = data.needs(section, _time);
        if (stale) { title = "Saved " + Forecast.ageLabel(_time-data.stamps[section]); }
        centered(dc, 52, G.FONT_SMALL, title, stale ? GOLD : WHITE, 259);
    }

    private function columns(dc, data as WeatherStore, daily, first) {
        var series = (daily ? data.days : data.hours) as Lang.Array<Lang.Array>;
        if (daily && series.size() > 1) { first = data.today(_time) + 1; }
        heading(dc, data, daily ? "Daily" : "Hourly", daily ? 1 : 2);
        if (!daily) {
            if (first + group*4 >= series.size()) { group = 0; }
            var groups = (series.size() - first + 3) / 4;
            dc.setPenWidth(sx(7)+1);
            for (var i = 0; i < groups; ++i) {
                WeatherArt.ink(dc, i == group ? WHITE : 0x555555);
                if (_w == _h) {
                    dc.drawArc(_w/2, _h/2, _w/2-sx(8), G.ARC_CLOCKWISE, 39-i*7, 34-i*7);
                } else {
                    dc.drawLine(_w-sx(55+i*17), sy(56), _w-sx(66+i*17), sy(56));
                }
            }
            dc.setPenWidth(1);
            first += group*4;
        }
        var width = sx(94);
        for (var col = 0; col < 4; ++col) {
            var x = sx(80 + 98*col);
            if (col > 0) {
                WeatherArt.ink(dc, 0x888888);
                dc.drawLine(x-sx(49), sy(88), x-sx(49), sy(355));
            }
            if (first+col >= series.size()) { continue; }
            var row = series[first+col];
            var epoch = row[Forecast.EPOCH];
            var title = daily ? Forecast.weekday(data.dayOf(epoch)) : Forecast.hourLabel(data.hourOf(epoch), data.clock24);
            label(dc, x, 115, G.FONT_XTINY, title, WHITE, width);
            WeatherArt.icon(dc, x, sy(165), sy(27), row[Forecast.ICON]);
            var high = Forecast.temperature(row[Forecast.TEMP], data.metric);
            number(dc, x, daily ? 220 : 226, G.FONT_NUMBER_MILD, high, true, width);
            if (daily) {
                WeatherArt.ink(dc, WHITE);
                dc.drawLine(x-sx(30), sy(251), x+sx(30), sy(251));
                number(dc, x, 283, G.FONT_NUMBER_MILD,
                    Forecast.temperature(row[Forecast.LOW], data.metric), true, width);
            } else if (row[Forecast.SPEED] != null) {
                var speed = Forecast.speed(row[Forecast.SPEED], data.metric).toString();
                var direction = Forecast.compass(row[Forecast.DIR]);
                var wind = speed + " " + direction;
                if (dc.getTextWidthInPixels(wind, G.FONT_XTINY) > width) {
                    wind = speed + direction;
                    if (dc.getTextWidthInPixels(wind, G.FONT_XTINY) > width) { wind = speed; }
                }
                WeatherArt.ink(dc, WHITE);
                dc.drawText(x, sy(280), textFace(G.FONT_XTINY, wind, false), wind, CENTER);
            }
            // Compact AccuWeather responses omit wind and daily probabilities.
            // Show the night icon and a rain-chance bar in the available space.
            var pop = row[Forecast.POP];
            if (daily && pop == null && row[Forecast.NIGHT] != 0) {
                WeatherArt.icon(dc, x, sy(337), sy(19), row[Forecast.NIGHT]);
            } else if (!daily && row[Forecast.SPEED] == null) {
                label(dc, x, 285, G.FONT_XTINY, percent(pop), BLUE, width);
                if (pop != null) {
                    var barWidth = sx(62);
                    WeatherArt.ink(dc, 0x555555);
                    dc.fillRectangle(x-barWidth/2, sy(323), barWidth, sy(7));
                    if (pop > 0) {
                        WeatherArt.ink(dc, BLUE);
                        dc.fillRectangle(x-barWidth/2, sy(323), 1+(barWidth-1)*pop/100, sy(7));
                    }
                }
            } else {
                label(dc, x, 337, G.FONT_XTINY, percent(pop), BLUE, width);
            }
        }
    }

    private function grid(dc, left, right, top, bottom) {
        // One pre-drawn dotted row replaces a loop over every dash.
        var dots = WatchUi.loadResource(Rez.Drawables.Grid);
        for (var k = 0; k < 4; ++k) {
            dc.drawBitmap(left, top+(bottom-top)*k/4, dots);
        }
        WeatherArt.ink(dc, 0x555555);
        dc.drawLine(left, bottom, right, bottom);
    }

    private function trend(dc, data as WeatherStore, start) {
        var count = data.hours.size() - start;
        heading(dc, data, count.toString() + "-Hour Trend", 2);
        WeatherArt.ink(dc, GOLD);
        dc.fillRectangle(sx(66), sy(98), sx(18), sy(6));
        label(dc, sx(145), 101, G.FONT_XTINY, "Temp.", WHITE, sx(114));
        WeatherArt.ink(dc, BLUE);
        dc.fillRectangle(sx(221), sy(98), sx(18), sy(6));
        label(dc, sx(306), 101, G.FONT_XTINY, "Precip.", WHITE, sx(130));

        var temps = new [count];
        var min = 1000;
        var max = -1000;
        for (var i = start; i < data.hours.size(); ++i) {
            var n = Forecast.temperature(data.hours[i][Forecast.TEMP], data.metric);
            temps[i-start] = n;
            if (n < min) { min = n; }
            if (n > max) { max = n; }
        }
        // Pad a flat series so the range never collapses to zero.
        min -= 1;
        max += 1;
        if (max-min < 4) { max += 1; min -= 1; }
        var left = sx(71);
        var right = sx(341);
        var top = sy(147);
        var bottom = sy(315);
        grid(dc, left, right, top, bottom);
        label(dc, sx(382), 147, G.FONT_XTINY, max.toString()+"°", GRAY, sx(80));
        label(dc, sx(382), 231, G.FONT_XTINY, Forecast.round((max+min)*0.5).toString()+"°", GRAY, sx(80));
        label(dc, sx(382), 315, G.FONT_XTINY, min.toString()+"°", GRAY, sx(80));

        var prevX = 0;
        var prevY = 0;
        var span = count > 1 ? count-1 : 1;
        dc.setPenWidth(sy(4)+1);
        for (var j = 0; j < count; ++j) {
            var row = data.hours[start+j];
            var x = left+(right-left)*j/span;
            var pop = row[Forecast.POP];
            if (pop != null && pop > 0) {
                var bar = ((bottom-top)*pop/100).toNumber();
                WeatherArt.ink(dc, BLUE);
                dc.fillRectangle(x-sx(8), bottom-bar, sx(16), bar);
            }
            var py = bottom - (temps[j]-min)*(bottom-top)/(max-min);
            WeatherArt.ink(dc, GOLD);
            if (j > 0) { dc.drawLine(prevX,prevY,x,py); }
            else { dc.fillCircle(x, py, sy(2)+1); }
            prevX = x;
            prevY = py;
            if (j == count-1 || (count > 2 && j == count*2/3-1) || (count > 4 && j == count/3-1)) {
                var hour = data.hourOf(row[Forecast.EPOCH]);
                label(dc, x, 348, G.FONT_XTINY, Forecast.hourLabel(hour, data.clock24), GRAY, sx(81));
            }
        }
        dc.setPenWidth(1);
    }

    private function gauge(dc, left, pct) {
        var colors = left ? [0x00cc55, GOLD, 0xff7700, 0xff0000, 0xaa0000] :
                            [0x00dd55, GOLD, 0xff7700, 0xff0000, 0xaa55ff];
        var radius = _w/2 - sx(16);
        var width = sx(7)+1;
        dc.setPenWidth(width);
        for (var i = 0; i < 5; ++i) {
            WeatherArt.ink(dc, pct == null ? 0x555555 : colors[i]);
            var a = left ? 229-20*i : 311+20*i;
            dc.drawArc(_w/2, _h/2, radius, left ? G.ARC_CLOCKWISE : G.ARC_COUNTER_CLOCKWISE,
                a%360, (a+(left ? -17 : 17))%360);
        }
        if (pct != null) {
            var theta = Math.toRadians(left ? 229-pct*0.97 : 311+pct*0.97);
            var u = Math.cos(theta);
            var v = -Math.sin(theta);
            WeatherArt.ink(dc, WHITE);
            dc.drawLine(_w/2+(radius-width)*u,_h/2+(radius-width)*v,
                _w/2+(radius+width)*u,_h/2+(radius+width)*v);
        }
        dc.setPenWidth(1);
    }

    private function conditions(dc, data as WeatherStore) {
        var row = data.current as Lang.Array;
        var uv = row[Forecast.UV];
        var humidity = row[Forecast.HUMIDITY];
        var dew = row[Forecast.DEW];
        var uvPct = uv == null ? null : (uv >= 11 ? 100 : uv * 9);
        gauge(dc, true, humidity);
        gauge(dc, false, uvPct);
        var today = data.today(_time);
        var air = today < 0 ? null : data.days[today][Forecast.AIR];
        if (data.airIndex != null && _time-data.airTime < 7200) {
            // Keep the first and last digits clear of the round screen edge.
            var title = "Air Quality " + data.airIndex.toString();
            if (dc.getTextWidthInPixels(title, G.FONT_XTINY) > sx(254)) {
                title = "AQI " + data.airIndex.toString();
            }
            centered(dc, 52, G.FONT_XTINY, title, WHITE, 254);
            air = Forecast.airLabel(data.airIndex);
        } else {
            heading(dc, data, air == null ? "Conditions" : "Air Quality", 0);
        }
        if (air == null) {
            centered(dc, 105, G.FONT_MEDIUM, row[Forecast.PHRASE], WHITE, 318);
        } else {
            centered(dc, 105, G.FONT_LARGE, air, WHITE, 308);
        }
        WeatherArt.ink(dc, GRAY);
        dc.drawLine(_w/2, sy(147), _w/2, sy(296));
        label(dc, sx(135), 171, G.FONT_XTINY, "Dew Point", WHITE, sx(170));
        label(dc, sx(319), 171, G.FONT_XTINY, "UV Index", WHITE, sx(170));
        number(dc, sx(135), 227, G.FONT_NUMBER_MEDIUM, Forecast.temperature(dew, data.metric), true, sx(157));
        number(dc, sx(319), 227, G.FONT_NUMBER_MEDIUM, uv == null ? null : Forecast.round(uv), false, sx(157));
        var dewLabel = dew == null ? "--" : (dew < 10 ? "Dry" : (dew < 16 ? "Comfort" : (dew < 21 ? "Humid" : "Very humid")));
        var uvLabel = uv == null ? "--" : (uv < 3 ? "Low" : (uv < 6 ? "Moderate" :
            (uv < 8 ? "High" : (uv < 11 ? "Very high" : "Extreme"))));
        label(dc, sx(135), 282, G.FONT_XTINY, dewLabel, WHITE, sx(163));
        label(dc, sx(319), 282, G.FONT_XTINY, uvLabel, WHITE, sx(163));
        centered(dc, 344, G.FONT_SMALL, "Humidity " + percent(humidity), WHITE, 283);
    }

    private function pressure(dc, data as WeatherStore) {
        centered(dc, 52, G.FONT_SMALL, "Pressure", WHITE, 259);
        var value = Forecast.pressureLabel(data.detail(Forecast.PRESSURE), data.pressureUnit);
        var font = _w >= 400 || _h < 200 ? G.FONT_NUMBER_MEDIUM : G.FONT_NUMBER_HOT;
        if (value.equals("--") || (data.pressureUnit == Forecast.INHG && dc.getTextWidthInPixels(".", font) == 0)) {
            font = G.FONT_LARGE;
        }
        centered(dc, 141, font, value, WHITE, 350);
        var unit = Forecast.pressureUnitLabel(data.pressureUnit);
        var stale = data.needs(0, _time);
        if (stale) { unit += "   " + Forecast.ageLabel(_time-data.stamps[0]); }
        centered(dc, 216, G.FONT_XTINY, unit, stale ? GOLD : BLUE, 312);

        WeatherArt.ink(dc, 0x666666);
        dc.drawLine(sx(53), sy(249), sx(401), sy(249));
        dc.drawLine(_w/2, sy(249), _w/2, sy(363));
        var distance = Forecast.visibilityLabel(data.detail(Forecast.VISIBILITY), data.metric);
        if (!distance.equals("--")) { distance += data.metric ? " km" : " mi"; }
        var clouds = dc.getTextWidthInPixels("Cloud Cover", G.FONT_XTINY) > sx(174) ? "Clouds" : "Cloud Cover";
        label(dc, sx(136), 281, G.FONT_XTINY, "Visibility", WHITE, sx(174));
        label(dc, sx(318), 281, G.FONT_XTINY, clouds, WHITE, sx(174));
        label(dc, sx(136), 335, G.FONT_SMALL, distance, WHITE, sx(170));
        label(dc, sx(318), 335, G.FONT_SMALL, percent(data.detail(Forecast.CLOUD_COVER)), WHITE, sx(170));
    }
}
