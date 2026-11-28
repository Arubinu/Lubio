import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing: android/key.properties (local, ignored by git) or the
// LUBIO_KEYSTORE* environment variables (CI). Without them, release builds
// fall back to the debug key so that `flutter run --release` still works.
val keyProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) FileInputStream(f).use { load(it) }
}
fun signing(property: String, env: String): String? =
    keyProperties.getProperty(property) ?: System.getenv(env)?.takeIf { it.isNotEmpty() }
val releaseStoreFile = signing("storeFile", "LUBIO_KEYSTORE")

android {
    namespace = "fr.pergens.lubio"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Provisional application ID: final ID to decide before the first public release.
        applicationId = "fr.pergens.lubio"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseStoreFile != null) {
            create("release") {
                storeFile = rootProject.file(releaseStoreFile)
                storePassword = signing("storePassword", "LUBIO_KEYSTORE_PASSWORD")
                keyAlias = signing("keyAlias", "LUBIO_KEY_ALIAS")
                keyPassword = signing("keyPassword", "LUBIO_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
            // Reproducible builds (F-Droid): no git metadata in the APK.
            vcsInfo.include = false
        }
    }

    // No Google-signed dependency metadata in the APK: alternative stores
    // (F-Droid, IzzyOnDroid) reject or flag it, and it is useless outside Play.
    dependenciesInfo {
        includeInApk = false
        includeInBundle = false
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // AppCompat themes, required by the biometric prompt (local_auth).
    implementation("androidx.appcompat:appcompat:1.7.0")
}

// Reproducible builds (F-Droid): the ART baseline profile is not
// deterministic across machines; Lubio ships without it.
tasks.configureEach {
    if (name.contains("ArtProfile")) enabled = false
}
