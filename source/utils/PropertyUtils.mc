using Toybox.Application.Properties;

import Toybox.Lang;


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

}
