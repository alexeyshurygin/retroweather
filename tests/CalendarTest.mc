import Toybox.Test;
import Toybox.Time;

(:test)
function testPreviewAndCalendar(logger) {
    var data = new WeatherStore();
    var now = Time.now().value();
    data.preview(now);
    Test.assert(data.demo);
    Test.assertEqual(12, data.hours.size());
    Test.assertEqual(5, data.days.size());
    Test.assertEqual(0, data.firstHour(now));
    Test.assertEqual(0, data.today(now));
    Test.assertEqual(1, data.today(Time.today().value()+129600));
    Test.assertEqual(12, data.firstHour(now+86400));
    return true;
}
