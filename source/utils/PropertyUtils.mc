using Toybox.Application.Properties;

import Toybox.Lang;


// (:background): the recorder's service reads Record history and Clear history through it.
(:background)
module PropertyUtils {

    // Typed with Properties.ValueType, which is what Properties.getValue returns and
    // therefore the widest thing this can honestly hand back -- it is wider than
    // Application.PropertyValueType, which does not admit Array<Properties.ValueType>.
    // Copied from Matrix Time; Edition.isPremium, in the development build, is its first
    // caller here.
    function getPropertyElseDefault(
        propertyName as String,
        defaultValue as Properties.ValueType
    ) as Properties.ValueType {
        try {
            var value = Properties.getValue(propertyName);
            return (value != null) ? value : defaultValue;
        } catch (_) {
            return defaultValue;
        }
    }

    // An on/off setting. Anything but a boolean, a missing key included, is the default: a
    // value outside its type is read as the default (DESIGN.md §15.1). Lite does not declare
    // the Premium settings at all, and reads their defaults this way.
    function getBoolean(propertyName as String, defaultValue as Boolean) as Boolean {
        var value = getPropertyElseDefault(propertyName, defaultValue);
        return (value instanceof Lang.Boolean) ? value : defaultValue;
    }

    // A list setting, 0 to count - 1. Anything else, a missing key included, is the default
    // (DESIGN.md §15.1).
    function getChoice(propertyName as String, defaultValue as Number, count as Number) as Number {
        var value = getPropertyElseDefault(propertyName, defaultValue);
        return (value instanceof Lang.Number && value >= 0 && value < count) ? value : defaultValue;
    }

}
