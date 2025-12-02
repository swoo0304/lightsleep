plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    namespace = "com.example.lightsleep"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    compileOptions {
        // ✅ 1. Desugaring 활성화 추가
        isCoreLibraryDesugaringEnabled = true

        // 기존: sourceCompatibility = JavaVersion.VERSION_11
        // 기존: targetCompatibility = JavaVersion.VERSION_11
        // ✅ 2. Java 버전 1.8로 변경
        sourceCompatibility = JavaVersion.VERSION_1_8
        targetCompatibility = JavaVersion.VERSION_1_8
    }

    kotlinOptions {
        // 기존: jvmTarget = JavaVersion.VERSION_11.toString()
        // ✅ 3. Kotlin 타겟 버전도 1.8로 설정
        jvmTarget = JavaVersion.VERSION_1_8.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.lightsleep"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = 34//targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}


dependencies {
    // ✅ 4. Desugaring 라이브러리 추가 (이 줄이 필수!)
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
}
