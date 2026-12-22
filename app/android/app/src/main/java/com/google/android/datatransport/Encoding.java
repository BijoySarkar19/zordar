// ZORDAR stand-in. MediaPipe reports usage to Google through this library.
// The real library is left out of the build, and this version sends nothing.
package com.google.android.datatransport;

public final class Encoding {
    private Encoding() {}

    public static Encoding of(String name) {
        return new Encoding();
    }
}
