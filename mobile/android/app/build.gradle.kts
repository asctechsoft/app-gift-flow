import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // Reads android/app/google-services.json (Firebase project app-gift-flow).
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Optional store signing (git-ignored): android/key.properties with keyAlias,
// keyPassword, storeFile (relative to android/) and storePassword. Without it
// every build is signed with the debug key, so a fresh clone or CI still builds.
val keyProperties = Properties()
val keyPropertiesFile = rootProject.file("key.properties")
if (keyPropertiesFile.exists()) {
    FileInputStream(keyPropertiesFile).use { keyProperties.load(it) }
}

// App ID AdMob mẫu của Google: dùng cho mọi flavor trừ product (có ADMOB_APP_ID thật).
val sampleAdmobAppId = "ca-app-pub-3940256099942544~3347511713"

android {
    namespace = "com.asc.gift_flow"
    // permission_handler_android 14 needs compileSdk 37; it is backward
    // compatible, so pin it. Same value as muvik / smart_drink.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications cần desugaring (java.time trên Android cũ).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.asc.gift_flow"
        // API 24+: record, ML Kit and secure storage requirements.
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["admobAppId"] = sampleAdmobAppId
    }

    signingConfigs {
        create("store") {
            if (keyPropertiesFile.exists()) {
                keyAlias = keyProperties["keyAlias"] as String
                keyPassword = keyProperties["keyPassword"] as String
                storeFile = rootProject.file(keyProperties["storeFile"] as String)
                storePassword = keyProperties["storePassword"] as String
            }
        }
    }

    // Flavor names are read in Dart by asc_common AscBuildFlavor (`appFlavor`),
    // same four names and same dimension as muvik / smart_drink.
    // alpha = debug screens + test options, dev = test options/logs,
    // product = store build, claude = builds driven by Claude Code.
    // Same applicationId for all, so google-services.json matches every flavor.
    flavorDimensions += "environment"
    productFlavors {
        create("alpha") {
            dimension = "environment"
            versionNameSuffix = "-alpha"
        }
        create("dev") {
            dimension = "environment"
            versionNameSuffix = "-dev"
        }
        create("product") {
            dimension = "environment"
            // App ID AdMob thật của app (dạng ca-app-pub-XXXX~YYYY): truyền
            // -PADMOB_APP_ID=... hoặc khai báo trong android/gradle.properties (git-ignored).
            // Chưa có thì dùng App ID mẫu của Google để build vẫn chạy (không hiện ads thật).
            manifestPlaceholders["admobAppId"] =
                (project.findProperty("ADMOB_APP_ID") as String?) ?: sampleAdmobAppId
        }
        create("claude") {
            dimension = "environment"
            versionNameSuffix = "-claude"
        }
    }

    buildTypes {
        release {
            // Store key when android/key.properties exists, else the debug key
            // so `flutter run --release` works without secrets.
            signingConfig = if (keyPropertiesFile.exists()) {
                signingConfigs.getByName("store")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
