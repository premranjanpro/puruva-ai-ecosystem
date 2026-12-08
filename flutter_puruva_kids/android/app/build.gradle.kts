plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
    id("kotlin-android")
}

android {
    namespace = "hello24.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "hello24.kids"
        // Godot 4.3 requires minSdk 24 (Android 7.0).
        // We target Android 9+ (sdk 28) — 24 satisfies both Flutter and Godot.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // Godot 4.3: arm64-v8a only for production (reduces APK size).
        // Add x86_64 here only for emulator testing.
        ndk {
            abiFilters += listOf("arm64-v8a", "x86_64")
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }

    androidResources {
        noCompress += listOf("pck")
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
    // ── Godot 4.3 Android Library ─────────────────────────────────────────────────
    // Local AAR (downloaded to android/app/libs/godot-lib.aar — 86.5 MB)
    // Faster builds — no internet required.
    implementation(files("libs/godot-lib.aar"))

    // Maven Central fallback (uncomment if local AAR is missing):
    // implementation("org.godotengine:godot:4.3.0.stable")

    // FragmentActivity support (needed by GodotHostPlugin.kt)
    implementation("androidx.fragment:fragment-ktx:1.8.3")
}
