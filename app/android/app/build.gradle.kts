import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The release keystore lives outside version control (key.properties and
// *.jks are gitignored). Without it, `flutter build apk --release` falls
// back to the debug key so a fresh checkout still builds.
val releaseKeyFile = rootProject.file("key.properties")
val releaseKey: Properties = Properties()
if (releaseKeyFile.exists()) {
    releaseKeyFile.inputStream().use { stream -> releaseKey.load(stream) }
}

android {
    namespace = "ai.yourtaich.yourtaich"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "ai.yourtaich.yourtaich"
        // PRoot may exec guest binaries inside app-private storage. Android 10+
        // blocks that for targetSdk >= 29, which is why the on-device runtime
        // targets 28 (the same choice Termux and dsh-Go make). The app is
        // distributed by sideload; this is not a Play Store build.
        minSdk = 26
        targetSdk = 28
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // The bundled PRoot runtime is arm64-only; shipping other ABIs would
        // add dead weight (and the x86 CMake objects some plugins build).
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    androidResources {
        // rootfs.tar.xz is already compressed; storing it avoids a pointless
        // deflate pass and speeds up installation.
        noCompress += listOf("xz")
    }

    if (releaseKeyFile.exists()) {
        signingConfigs {
            create("release") {
                storeFile = rootProject.file(releaseKey.getProperty("storeFile"))
                storePassword = releaseKey.getProperty("storePassword")
                keyAlias = releaseKey.getProperty("keyAlias")
                keyPassword = releaseKey.getProperty("keyPassword")
            }
        }
    }

    lint {
        // targetSdk 28 is deliberate (PRoot must exec app-private binaries).
        // The Play Store rule lint enforces does not apply to sideload builds.
        checkReleaseBuilds = false
    }

    buildTypes {
        release {
            signingConfig = if (releaseKeyFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = false
            // AGP 9 rejects shrinkResources unless code shrinking is on.
            isShrinkResources = false
        }
    }

    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }
}

dependencies {
    implementation("org.apache.commons:commons-compress:1.27.1")
    implementation("org.tukaani:xz:1.10")
    implementation("androidx.core:core-ktx:1.15.0")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
