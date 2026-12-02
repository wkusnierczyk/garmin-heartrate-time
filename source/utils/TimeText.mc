import Toybox.Lang;


module TimeText {

    // The time as the face shows it: "HH:MM" on a 24-hour watch, "H:MM" on a 12-hour one,
    // where midnight and noon read 12. hour is 0 to 23, as System.getClockTime gives it.
    function hoursAndMinutes(hour as Number, minute as Number, is24Hour as Boolean) as String {
        if (is24Hour) {
            return hour.format("%02d") + ":" + minute.format("%02d");
        }
        var h = hour % 12;
        if (h == 0) {
            h = 12;
        }
        return h.format("%d") + ":" + minute.format("%02d");
    }

    // The seconds as they follow the time: ":07".
    function seconds(second as Number) as String {
        return ":" + second.format("%02d");
    }

    // What stands beside the time on a 12-hour watch. hour is 0 to 23.
    function meridiem(hour as Number) as String {
        return (hour % 24 >= 12) ? "PM" : "AM";
    }

}
