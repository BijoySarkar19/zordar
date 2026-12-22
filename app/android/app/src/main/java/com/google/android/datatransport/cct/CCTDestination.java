// ZORDAR stand-in. MediaPipe reports usage to Google through this library.
// The real library is left out of the build, and this version sends nothing.
package com.google.android.datatransport.cct;

import com.google.android.datatransport.runtime.Destination;

public final class CCTDestination implements Destination {
    public static final CCTDestination INSTANCE = new CCTDestination();

    private CCTDestination() {}
}
