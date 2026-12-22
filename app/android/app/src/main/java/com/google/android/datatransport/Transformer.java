// ZORDAR stand-in. MediaPipe reports usage to Google through this library.
// The real library is left out of the build, and this version sends nothing.
package com.google.android.datatransport;

public interface Transformer<T, U> {
    U apply(T value);
}
