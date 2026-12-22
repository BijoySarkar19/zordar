import java.net.URI
import java.security.MessageDigest
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The signing key is never in this repository. See docs/RELEASE.md.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val hasReleaseKey = keyProperties.containsKey("storeFile")

android {
    namespace = "io.github.bijoysarkar19.zordar"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "io.github.bijoysarkar19.zordar"
        minSdk = 26 // Android 8, from docs/PRD.md
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Without the release key, use the debug key, so anyone can build and test.
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
            proguardFiles("proguard-rules.pro")
        }
    }

    packaging {
        // Smaller download: native libraries are compressed inside the APK.
        jniLibs.useLegacyPackaging = true
    }

    androidResources {
        noCompress += "task"
    }

    sourceSets["main"].assets.srcDir(layout.buildDirectory.dir("poseModels"))
}

// The released app is for ARM phones and tablets. Leaving out the libraries for
// emulators saves about 10 MB. Debug builds keep them, and so do release builds
// that GitHub tests on an emulator.
val forEmulator = System.getenv("ZORDAR_EMULATOR") == "true"
androidComponents {
    onVariants(selector().withBuildType("release")) {
        if (!forEmulator) it.packaging.jniLibs.excludes.addAll("lib/x86/**", "lib/x86_64/**")
    }
}

flutter {
    source = "../.."
}

dependencies {
    val camerax = "1.5.3"
    implementation("androidx.camera:camera-camera2:$camerax")
    implementation("androidx.camera:camera-lifecycle:$camerax")
    implementation("androidx.camera:camera-video:$camerax")
    implementation("androidx.camera:camera-view:$camerax")
    implementation("androidx.camera:camera-effects:$camerax")
    implementation("com.google.mediapipe:tasks-vision:0.10.29")
    implementation("com.google.zxing:core:3.5.3")
}

// MediaPipe uses this library to send usage reports to Google. ZORDAR sends
// nothing to the internet, so it is replaced by the empty classes in
// src/main/java/com/google/android/datatransport.
configurations.all {
    exclude(group = "com.google.android.datatransport")
}

/** Downloads the pose models once, and accepts only the exact files we tested. */
abstract class FetchPoseModels : DefaultTask() {
    @get:Input
    abstract val checksums: MapProperty<String, String>

    @get:OutputDirectory
    abstract val folder: DirectoryProperty

    @TaskAction
    fun fetch() {
        for ((name, wanted) in checksums.get()) {
            val file = folder.file("$name.task").get().asFile
            if (file.exists() && sha256(file.readBytes()) == wanted) continue
            val url = "https://storage.googleapis.com/mediapipe-models/pose_landmarker/$name/float16/1/$name.task"
            val bytes = URI(url).toURL().openStream().use { it.readBytes() }
            check(sha256(bytes) == wanted) { "$name.task is not the file we expected" }
            file.writeBytes(bytes)
        }
    }

    private fun sha256(bytes: ByteArray) =
        MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }
}

val fetchPoseModels = tasks.register<FetchPoseModels>("fetchPoseModels") {
    folder.set(layout.buildDirectory.dir("poseModels"))
    checksums.set(
        mapOf(
            "pose_landmarker_lite" to "59929e1d1ee95287735ddd833b19cf4ac46d29bc7afddbbf6753c459690d574a",
            "pose_landmarker_full" to "5134a3aad27a58b93da0088d431f366da362b44e3ccfbe3462b3827a839011b1",
        ),
    )
}
tasks.named("preBuild") { dependsOn(fetchPoseModels) }
