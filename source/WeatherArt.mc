using Toybox.Graphics as G;
import Toybox.Math;
import Toybox.WatchUi;

// All artwork is drawn at the final resolution. No full-screen bitmap is
// needed on the 64 KiB watches. Radius is in device pixels.
module WeatherArt {
    const WHITE = 0xffffff;
    const AMBER = 0xffb638;
    const BLUE = 0x00aaff;
    const GRAY = 0xaaaaaa;

    function ink(dc, color) {
        dc.setColor(color, G.COLOR_TRANSPARENT);
    }

    function night(icon) { return icon >= 33; }

    function rainy(icon) {
        return (icon >= 12 && icon <= 18) || icon == 26 || icon == 29 ||
            (icon >= 39 && icon <= 42);
    }

    // The gradient and precipitation are static. One blit replaces
    // 101 overlapping, antialiased disks on each visit to Now.
    (:amoled)
    function sky(dc, icon) {
        var drawable;
        if (night(icon)) {
            drawable = rainy(icon) ? Rez.Drawables.NightRain : Rez.Drawables.Night;
        } else if ((icon >= 1 && icon <= 6) || icon == 30) {
            drawable = Rez.Drawables.Sunlight;
        } else {
            drawable = rainy(icon) ? Rez.Drawables.Rain : Rez.Drawables.Overcast;
        }
        dc.drawBitmap(0, 0, WatchUi.loadResource(drawable));
    }

    (:mip)
    function sky(dc, icon) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var dark = night(icon);
        var sun = (icon >= 1 && icon <= 6) || icon == 30;
        var wet = rainy(icon);
        // The sunny strips are opaque and cover the whole screen.
        if (!sun) {
            dc.setColor(WHITE, G.COLOR_BLACK);
            dc.clear();
        }
        backdrop(dc, w, h, dark, sun);
        if (dark || wet) {
            ink(dc, dark ? 0x5555aa : 0x557788);
            for (var j = 0; j < 32; ++j) {
                var px = (j*83+31)%w;
                var py = (j*j*13+41)%h;
                if (wet) { dc.drawLine(px, py, px-w/60, py+h/36); }
                else { dc.fillCircle(px, py, 1+j%2); }
            }
        }
    }

    // Split the dithered sky into 60-row strips. At most one decoded
    // strip is live at a time, leaving room for the network callback.
    (:sky)
    function backdrop(dc, w, h, dark, sun) {
        if (!sun) {
            if (!dark) {
                ink(dc, 0x000055);
                dc.fillCircle(w/2, h/2, w/2);
            }
            return;
        }
        dc.drawBitmap(0, 0, WatchUi.loadResource(Rez.Drawables.Sky0));
        dc.drawBitmap(0, 60, WatchUi.loadResource(Rez.Drawables.Sky1));
        dc.drawBitmap(0, 120, WatchUi.loadResource(Rez.Drawables.Sky2));
        dc.drawBitmap(0, 180, WatchUi.loadResource(Rez.Drawables.Sky3));
    }

    (:flat)
    function backdrop(dc, w, h, dark, sun) {
        if (!sun) { return; }
        dc.drawBitmap(0, 0, WatchUi.loadResource(Rez.Drawables.Sky0));
        dc.drawBitmap(0, 60, WatchUi.loadResource(Rez.Drawables.Sky1));
        dc.drawBitmap(0, 120, WatchUi.loadResource(Rez.Drawables.Sky2));
    }

    function sun(dc, x, y, r) {
        ink(dc, AMBER);
        dc.setPenWidth(r/14 + 1);
        var mid = r*7/10;
        var diagonal = r*7/10;
        var inner = r/2;
        for (var i = -1; i <= 1; i += 2) {
            dc.drawLine(x+i*mid, y, x+i*r, y);
            dc.drawLine(x, y+i*mid, x, y+i*r);
            dc.drawLine(x+i*inner, y-inner, x+i*diagonal, y-diagonal);
            dc.drawLine(x+i*inner, y+inner, x+i*diagonal, y+diagonal);
        }
        dc.fillCircle(x, y, r/2);
        dc.setPenWidth(1);
    }

    function moon(dc, x, y, r) {
        // Two arcs of a crescent represented by an outer disk and shadow.
        ink(dc, 0xffe8aa);
        dc.fillCircle(x, y, r*4/5);
        ink(dc, 0x11152f);
        dc.fillCircle(x+r/3, y-r/3, r*2/3);
    }

    function cloud(dc, x, y, r, edge) {
        var a = r*3/10 + edge;
        var b = r*5/10 + edge;
        dc.fillCircle(x-r*6/10, y, a);
        dc.fillCircle(x-r/5, y-r/5, b);
        dc.fillCircle(x+r/4, y-r/12, r*4/10+edge);
        dc.fillCircle(x+r*6/10, y, a);
        dc.fillRectangle(x-r*6/10, y, r*12/10+1, a+1);
    }

    (:amoled)
    function icon(dc, x, y, r, code) {
        WeatherIcons.draw(dc, x, y, r, code);
    }

    (:mip)
    function icon(dc, x, y, r, code) {
        vectorIcon(dc, x, y, r, code);
    }

    function vectorIcon(dc, x, y, r, code) {
        if (code == 0) {
            ink(dc, GRAY);
            dc.drawLine(x-r/2, y, x+r/2, y);
            return;
        }
        if (code == 1 || code == 2 || code == 30) { sun(dc, x, y, r); return; }
        if (code == 33 || code == 34) { moon(dc, x, y, r); return; }
        var storm = (code >= 15 && code <= 17) || code == 41 || code == 42;
        var rain = rainy(code);
        var snow = (code >= 19 && code <= 25) || code == 29 || code == 31 || code >= 43;
        var mist = code == 11 || code == 5 || code == 32 || code == 37;
        var partly = (code >= 3 && code <= 6) || code == 13 || code == 14 ||
            code == 16 || code == 17 || code == 20 || code == 21 || code == 23 ||
            (code >= 35 && code != 38);
        if (partly) {
            if (night(code)) { moon(dc, x+r/3, y-r/3, r*2/3); }
            else { sun(dc, x+r/3, y-r/3, r*2/3); }
        }
        var cy = y + (rain || snow || mist ? 0 : r/4);
        var cx = partly ? x-r/10 : x;
        var cr = partly ? r*9/10 : r;
        ink(dc, 0x111522);
        cloud(dc, cx, cy, cr, r/16+1);
        ink(dc, WHITE);
        cloud(dc, cx, cy, cr, 0);
        if (mist) {
            ink(dc, GRAY);
            dc.setPenWidth(1+r/16);
            dc.drawLine(x-r*2/3, y+r/2, x+r*2/3, y+r/2);
            dc.drawLine(x-r/2, y+r*3/4, x+r/2, y+r*3/4);
        }
        if (rain || snow) {
            dc.setPenWidth(1+r/14);
            for (var i = -1; i < 2; ++i) {
                var dx = x+i*r/2;
                var dy = y+r/2;
                if (snow) {
                    ink(dc, 0x99ddff);
                    dc.fillCircle(dx, dy+r/6, r/12+1);
                } else {
                    ink(dc, BLUE);
                    dc.drawLine(dx, dy, dx-r/6, dy+r/3);
                }
            }
        }
        if (storm) {
            ink(dc, 0x111522);
            dc.setPenWidth(2+r/4);
            dc.drawLine(x+r/6, y, x-r/6, y+r/3);
            dc.drawLine(x-r/6, y+r/3, x+r/6, y+r/3);
            dc.drawLine(x+r/6, y+r/3, x-r/5, y+r*3/4);
            ink(dc, AMBER);
            dc.setPenWidth(1+r/8);
            dc.drawLine(x+r/6, y, x-r/6, y+r/3);
            dc.drawLine(x-r/6, y+r/3, x+r/6, y+r/3);
            dc.drawLine(x+r/6, y+r/3, x-r/5, y+r*3/4);
        }
        dc.setPenWidth(1);
    }

    (:amoled)
    function droplet(dc, x, y, r) {
        dc.drawBitmap(x-21, y-21, WatchUi.loadResource(Rez.Drawables.Droplet));
    }

    (:mip)
    function droplet(dc, x, y, r) {
        ink(dc, WHITE);
        dc.setPenWidth(1+r/9);
        dc.drawArc(x, y+r/4, r*2/3, G.ARC_COUNTER_CLOCKWISE, 155, 25);
        dc.drawLine(x-r*3/5, y, x, y-r);
        dc.drawLine(x+r*3/5, y, x, y-r);
        dc.setPenWidth(1);
    }

    // Weather reports name the direction the wind comes FROM. Point downwind.
    function arrow(dc, x, y, r, degrees) {
        ink(dc, WHITE);
        if (degrees == null) { dc.drawCircle(x, y, r/2); return; }
        var angle = Math.toRadians(degrees + 180);
        var u = Math.sin(angle)*r;
        var v = -Math.cos(angle)*r;
        dc.fillPolygon([[x+u,y+v], [x-u*0.35-v*0.7,y-v*0.35+u*0.7],
            [x-u*0.25-v*0.25,y-v*0.25+u*0.25], [x-u,y-v],
            [x-u*0.25+v*0.25,y-v*0.25-u*0.25], [x-u*0.35+v*0.7,y-v*0.35-u*0.7]]);
    }
}
