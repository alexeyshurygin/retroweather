using Toybox.Graphics as G;
import Toybox.Lang;
import Toybox.WatchUi;

// The 965 normally rasterizes each string from a vector font. Keep the
// common Roboto glyphs in the graphics pool. Native fonts still handle
// names and descriptions outside the bitmap character set.
module WeatherFonts {
    var _faces as Lang.Array = new [G.FONT_NUMBER_HOT+1];

    function face(font, text, digits) {
        if (!digits && font != G.FONT_NUMBER_MEDIUM && font != G.FONT_NUMBER_HOT) {
            if (font != G.FONT_XTINY && font != G.FONT_SMALL) { return font; }
            var chars = text.toCharArray() as Lang.Array;
            for (var i = 0; i < chars.size(); ++i) {
                var c = chars[i].toNumber();
                if ((c < 32 || c > 126) && c != 176) { return font; }
            }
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
