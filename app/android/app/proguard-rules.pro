# MediaPipe finds these classes by name, from native code.
-keep class com.google.mediapipe.** { *; }
-keep class com.google.protobuf.** { *; }
-dontwarn com.google.mediapipe.**
-dontwarn com.google.auto.value.**
-dontwarn javax.lang.model.**
-dontwarn autovalue.shaded.**

# MediaPipe's logger looks for its own name among the running methods, and stops
# with an error if it is not there. Without this rule the released app closed as
# soon as it looked for people.
-keep class com.google.common.flogger.** { *; }
