import Toybox.Lang;


// A page of the face's recording (DESIGN.md §16.2): the 360 minutes of one UTC quarter of a day,
// one byte a minute, in a ByteArray of SIZE bytes stored as one value. Page number P holds the
// minutes P * 360 to P * 360 + 359 (UTC minutes since the epoch) and is stored under slot
// P mod PAGES (Retention.Plan).
//
//   bytes 0 to 3     page     P, unsigned, big-endian
//   bytes 4, 5       from     minutes before this offset have been erased by retention (R6)
//   bytes 6, 7       upto     the system's history has been taken in up to this offset: the cursor
//   bytes 8 to 367   bpm      the heart rate of each minute, 1 to 254; 0 for none
//   bytes 368 to 371 from and upto again: the integrity check
//
// Pure, and (:background): the service records into the same pages.
(:background)
module Page {

    const SIZE = 372;
    const MINUTES = 360;
    // Where the minutes start, and where the second copy of from and upto is.
    const HEAD = 8;
    const TAIL = 368;

    // What a slot holds (§16.2): nothing; the page asked for; another page's remains; or anything
    // else (not a ByteArray, another length, the two copies differing, an offset over 360).
    enum {
        ABSENT,
        GOOD,
        STALE,
        DAMAGED
    }

    // The first minute of page p.
    function first(p as Number) as Number {
        return p * MINUTES;
    }

    // A new page p: no minute, upto 0, and from as given (the offset of the first minute that may
    // be kept: 0 unless the page begins before the keep floor).
    function make(p as Number, from as Number) as ByteArray {
        var b = new [SIZE]b;
        b[0] = (p >> 24) & 0xFF;
        b[1] = (p >> 16) & 0xFF;
        b[2] = (p >> 8) & 0xFF;
        b[3] = p & 0xFF;
        setFrom(b, from);
        setUpto(b, 0);
        return b;
    }

    function number(b as ByteArray) as Number {
        return (b[0] << 24) | (b[1] << 16) | (b[2] << 8) | b[3];
    }

    function from(b as ByteArray) as Number {
        return (b[4] << 8) | b[5];
    }

    function upto(b as ByteArray) as Number {
        return (b[6] << 8) | b[7];
    }

    // Both copies at once, so that a page in memory never fails its own check.
    function setFrom(b as ByteArray, offset as Number) as Void {
        b[4] = (offset >> 8) & 0xFF;
        b[5] = offset & 0xFF;
        b[TAIL] = b[4];
        b[TAIL + 1] = b[5];
    }

    function setUpto(b as ByteArray, offset as Number) as Void {
        b[6] = (offset >> 8) & 0xFF;
        b[7] = offset & 0xFF;
        b[TAIL + 2] = b[6];
        b[TAIL + 3] = b[7];
    }

    // The checked contents of a slot, for page p (§16.2's table).
    function check(value as Object?, p as Number) as Number {
        var n = numberOf(value);
        if (n == null) {
            return (value == null) ? ABSENT : DAMAGED;
        }
        return (n == p) ? GOOD : STALE;
    }

    // The page number a well-formed page holds, or null for nothing or anything damaged.
    function numberOf(value as Object?) as Number? {
        if (!(value instanceof ByteArray)) {
            return null;
        }
        var b = value as ByteArray;
        if (b.size() != SIZE) {
            return null;
        }
        for (var i = 0; i < 4; i++) {
            if (b[4 + i] != b[TAIL + i]) {
                return null;
            }
        }
        if (from(b) > MINUTES || upto(b) > MINUTES) {
            return null;
        }
        return number(b);
    }

    // A sample's value as stored: 1 to 254, or 0 for none. Null, 0 and below, and 255 (the older
    // history call's marker for an invalid sample) are none; above 255 is stored as 254 (§16.2).
    function encode(value as Number?) as Number {
        if (value == null || value <= 0 || value == 255) {
            return 0;
        }
        return (value > 254) ? 254 : value;
    }

}
