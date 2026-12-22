# MediaPipe finds these classes by name, from native code.
-keep class com.google.mediapipe.** { *; }
-keep class com.google.protobuf.** { *; }
-dontwarn com.google.mediapipe.**
-dontwarn com.google.auto.value.**
-dontwarn javax.lang.model.**
-dontwarn autovalue.shaded.**

# MediaPipe's logger finds its parts by name when it starts. Without these names
# the released app closed as soon as it looked for people.
-keep class com.google.common.flogger.** { *; }
