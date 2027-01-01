using Toybox.Graphics as G;
import Toybox.Lang;
import Toybox.WatchUi;

// The 965 normally rasterizes each string from a vector font. Keep the
// common Roboto glyphs in the graphics pool. Native fonts still handle
// names and descriptions outside the bitmap character set.
module WeatherFonts {
    var _faces as Lang.Array = new [G.FONT_NUMBER_HOT+1];
    var _caption;
    var _speed;

    (:glance)
    function hasGlyphs(text) {
        var chars = text.toCharArray() as Lang.Array;
        for (var i = 0; i < chars.size(); ++i) {
            var c = chars[i].toNumber();
            if ((c < 32 || c > 126) && c != 176) { return false; }
        }
        return true;
    }

    // Load the small subsets for "Feels Like", precipitation and wind
    // on the first frame. Keep these alphabets in sync with fonts.xml.
    function overview(font, text) {
        if (_faces[font] == null && (font == G.FONT_SMALL || font == G.FONT_XTINY)) {
            var small = font == G.FONT_SMALL;
            var chars = small ? "0123456789°-Fe lsLik.%" : "0123456789NSEW- ow.";
            for (var i = 0; i < text.length(); ++i) {
                if (chars.find(text.substring(i, i+1)) == null) { return face(font, text, false); }
            }
            if (small) {
                if (_caption == null) { _caption = WatchUi.loadResource(Rez.Fonts.TextCaption); }
                return _caption;
            }
            if (_speed == null) { _speed = WatchUi.loadResource(Rez.Fonts.TextSpeed); }
            return _speed;
        }
        return face(font, text, false);
    }

    function face(font, text, digits) {
        if (!digits && font != G.FONT_NUMBER_MEDIUM && font != G.FONT_NUMBER_HOT) {
            if (font != G.FONT_XTINY && font != G.FONT_SMALL) { return font; }
            if (!hasGlyphs(text)) { return font; }
        }
        if (_faces[font] == null) {
            var id;
            switch (font) {
                case G.FONT_XTINY: id = Rez.Fonts.TextTiny; break;
                case G.FONT_SMALL: id = Rez.Fonts.TextSmall; break;
                case G.FONT_MEDIUM: id = Rez.Fonts.TextMedium; break;
                case G.FONT_LARGE: id = Rez.Fonts.TextLarge; break;
                case G.FONT_NUMBER_MILD: id = Rez.Fonts.TextMild; break;
                case G.FONT_NUMBER_MEDIUM: id = Rez.Fonts.TextNum; break;
                case G.FONT_NUMBER_HOT: id = Rez.Fonts.TextHot; break;
                default: return font;
            }
            _faces[font] = WatchUi.loadResource(id);
        }
        return _faces[font];
    }
}
