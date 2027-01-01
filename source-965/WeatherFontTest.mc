import Toybox.Graphics;
import Toybox.Test;
import Toybox.WatchUi;

(:test)
function testNumberWidths(logger) {
    var canvas = new WatchUi.Layer(null);
    var dc = canvas.getDc();
    var fonts = [Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM,
                 Graphics.FONT_NUMBER_MILD, Graphics.FONT_MEDIUM, Graphics.FONT_LARGE];
    var sizes = [152,128,103,61,71];
    for (var i = 0; i < fonts.size(); ++i) {
        var face = WeatherFonts.face(fonts[i],"23",true);
        Test.assertEqual(sizes[i],dc.getFontHeight(face));
        for (var n = 0; n < 10; ++n) {
            var text = n.toString();
            var width = dc.getTextWidthInPixels(text,face);
            Test.assertEqual(dc.getTextWidthInPixels(text,fonts[i]),width);
            if (i == 0) {
                Test.assert(2*width+37 > 166 && 2*width+37+38 > 210);
            } else if (i == 1) {
                Test.assert(2*width+31 <= 166 && 3*width+31 > 210);
            }
        }
    }
    return true;
}

(:test)
function testGlanceText(logger) {
    var canvas = new WatchUi.Layer(null);
    var dc = canvas.getDc();
    var sizes = [Graphics.FONT_LARGE, Graphics.FONT_SMALL];
    var faces = [Rez.Fonts.TextLarge, Rez.Fonts.TextSmall];
    var temperatures = ["0°", "73°", "-9°", "-30°", "103°"];
    for (var i = 0; i < sizes.size(); ++i) {
        var font = WatchUi.loadResource(faces[i]);
        Test.assertEqual(dc.getFontHeight(sizes[i]), dc.getFontHeight(font));
        for (var j = 0; j < temperatures.size(); ++j) {
            var text = temperatures[j];
            Test.assertEqual(dc.getTextWidthInPixels(text, sizes[i]), dc.getTextWidthInPixels(text, font));
        }
    }
    Test.assert(WeatherFonts.hasGlyphs("Light rain, -9°"));
    Test.assert(!WeatherFonts.hasGlyphs("Málaga"));
    Test.assertEqual(Graphics.FONT_XTINY, WeatherFonts.face(Graphics.FONT_XTINY, "Málaga", false));
    return true;
}

(:test)
function testOverviewText(logger) {
    var canvas = new WatchUi.Layer(null);
    var dc = canvas.getDc();
    var labels = ["Feels Like -12°", "100%", "--", "NNE 14", "SW 7", "Now"];
    for (var i = 0; i < labels.size(); ++i) {
        var size = i < 3 ? Graphics.FONT_SMALL : Graphics.FONT_XTINY;
        var font = WatchUi.loadResource(i < 3 ? Rez.Fonts.TextCaption : Rez.Fonts.TextSpeed);
        var text = labels[i];
        Test.assertEqual(dc.getFontHeight(size), dc.getFontHeight(font));
        Test.assertEqual(dc.getTextWidthInPixels(text, size), dc.getTextWidthInPixels(text, font));
    }
    Test.assertEqual(Graphics.FONT_XTINY, WeatherFonts.overview(Graphics.FONT_XTINY, "Málaga"));
    return true;
}
