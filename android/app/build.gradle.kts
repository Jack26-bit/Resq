import java.util.Base64
import java.util.Properties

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

val releaseApplicationId = providers.gradleProperty("resqApplicationId").orNull
val signingProperties = Properties()
val signingFile = rootProject.file("key.properties")
if (signingFile.isFile) signingFile.inputStream().use { signingProperties.load(it) }
val uploadKeyFile = signingProperties.getProperty("storeFile")
    ?.takeIf { it.isNotBlank() }
    ?.let { rootProject.file(it) }
val uploadSigningReady = uploadKeyFile?.isFile == true &&
    listOf("storePassword", "keyAlias", "keyPassword").all {
        !signingProperties.getProperty(it).isNullOrBlank()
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
        applicationId = if (localPreviewBuild) "com.example.resqnet_ai"
            else releaseApplicationId ?: "com.example.resqnet_ai"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["resqMapsApiKey"] = if (localPreviewBuild) ""
            else providers.gradleProperty("resqMapsApiKey").orNull.orEmpty()
    }

    signingConfigs {
        if (uploadSigningReady && !localPreviewBuild) {
            create("upload") {
                storeFile = uploadKeyFile
                storePassword = signingProperties.getProperty("storePassword")
                keyAlias = signingProperties.getProperty("keyAlias")
                keyPassword = signingProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        debug {
            if (localPreviewBuild) applicationIdSuffix = ".localpreview"
        }
        release {
            signingConfig = signingConfigs.findByName("upload")
        }
    }
}

androidComponents {
    beforeVariants(selector().all()) { variant ->
        if (localPreviewBuild && variant.buildType != "debug") variant.enable = false
    }
}

tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    doFirst {
        check(!releaseApplicationId.isNullOrBlank() &&
            !releaseApplicationId.startsWith("com.example.")) {
            "Set a permanent resqApplicationId before building a release."
        }
        check(uploadSigningReady) {
            "Configure a private Android upload key in android/key.properties."
        }
    }
}

flutter {
    source = "../.."
}
