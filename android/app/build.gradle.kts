import java.util.Base64

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services") apply false
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// A debug-only emulator build must not load hosted Firebase configuration or
// share the installed production app's data directory.
// Flutter's Gradle plugin reads the same base64-encoded dart-defines property.
val localPreviewBuild = project.findProperty("dart-defines")?.toString()
    ?.split(",")
    ?.filter { it.isNotBlank() }
    ?.any { String(Base64.getDecoder().decode(it), Charsets.UTF_8) == "RESQ_LOCAL_PREVIEW=true" }
    ?: false
if (!localPreviewBuild) {
    apply(plugin = "com.google.gms.google-services")
}

android {
    namespace = "com.example.resqnet_ai"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.resqnet_ai"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        debug {
            if (localPreviewBuild) applicationIdSuffix = ".localpreview"
        }
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

androidComponents {
    beforeVariants(selector().all()) { variant ->
        if (localPreviewBuild && variant.buildType != "debug") variant.enable = false
    }
}

flutter {
    source = "../.."
}
