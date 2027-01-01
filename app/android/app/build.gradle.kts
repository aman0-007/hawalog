plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "io.github.aman0007.wheezel"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.aman0007.wheezel"
        minSdk = 26 // the weasel's film needs Android 8
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // The permanent key comes from GitHub Secrets. Without it, the build uses a debug key, and Android then
    // refuses to install a new version over an old one.
    val ownKey = System.getenv("ANDROID_KEY_FILE")
    signingConfigs {
        if (ownKey != null) create("own") {
            storeFile = file(ownKey)
            storePassword = System.getenv("ANDROID_KEY_PASSWORD")
            keyAlias = "wheezel"
            keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (ownKey != null) "own" else "debug")
        }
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
