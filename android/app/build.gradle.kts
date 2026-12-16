import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// ---------------------------------------------------------------------------
// Release signing
// Credentials are read from android/key.properties (git-ignored) or from
// environment variables (for CI). Nothing secret is committed.
//   storeFile=/absolute/path/to/upload-keystore.jks
//   storePassword=...
//   keyAlias=upload
//   keyPassword=...
// ---------------------------------------------------------------------------
val keystoreProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
fun signingValue(key: String, env: String): String? =
    (keystoreProperties.getProperty(key) ?: System.getenv(env))?.takeIf { it.isNotBlank() }

val releaseStoreFile = signingValue("storeFile", "NEXUS_KEYSTORE_PATH")
val hasReleaseSigning = releaseStoreFile != null && file(releaseStoreFile).exists()

// AdMob application IDs. Debug builds use Google's official sample app ID;
// release builds use this app's AdMob app. Override the release value with
//   -PadmobAppId=ca-app-pub-XXXXXXXX~YYYYYYYY  or env ADMOB_APP_ID.
// (Unit IDs are chosen in lib/core/config/ad_config.dart; testing APKs are
// built with --dart-define=ADMOB_TEST_ADS=true so they only request test ads.)
val admobSampleAppId = "ca-app-pub-3940256099942544~3347511713"
val admobAppId: String = (project.findProperty("admobAppId") as String?)?.takeIf { it.isNotBlank() }
    ?: System.getenv("ADMOB_APP_ID")?.takeIf { it.isNotBlank() }
    ?: "ca-app-pub-7333057565331280~8499411191"

android {
    namespace = "com.nexusxi.fantasy"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.nexusxi.fantasy"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["admobAppId"] = admobSampleAppId
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(releaseStoreFile!!)
                storePassword = signingValue("storePassword", "NEXUS_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "NEXUS_KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "NEXUS_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            manifestPlaceholders["admobAppId"] = admobAppId
            // Without a configured keystore the release build falls back to
            // the debug key so it can still be installed for testing. Such a
            // build cannot be uploaded to Google Play.
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
