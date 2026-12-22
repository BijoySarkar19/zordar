// ZORDAR stand-in. MediaPipe reports usage to Google through this library.
// The real library is left out of the build, and this version sends nothing.
package com.google.android.datatransport.runtime;

import android.content.Context;
import com.google.android.datatransport.Encoding;
import com.google.android.datatransport.Transformer;
import com.google.android.datatransport.Transport;
import com.google.android.datatransport.TransportFactory;

public final class TransportRuntime {
    private static final TransportRuntime INSTANCE = new TransportRuntime();

    private TransportRuntime() {}

    public static void initialize(Context context) {}

    public static TransportRuntime getInstance() {
        return INSTANCE;
    }

    public TransportFactory newFactory(Destination destination) {
        return new TransportFactory() {
            @Override
            public <T> Transport<T> getTransport(
                    String name, Class<T> type, Encoding encoding, Transformer<T, byte[]> transformer) {
                return event -> {};
            }
        };
    }
}
