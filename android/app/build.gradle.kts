plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {

    namespace = "com.example.mystory"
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
        applicationId = "com.example.mystory"
        minSdk = flutter.minSdkVersion
        targetSdk = 37
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

// ★ 이 위치에 작성해야 합니다.
// android/app/build.gradle.kts

// android/app/build.gradle.kts 파일의 최하단부 설정

dependencies {
    // 코틀린 기본 자원 라이브러리만 남겨둡니다.
    implementation(platform("org.jetbrains.kotlin:kotlin-bom:1.8.0"))
}

// -------------------------------------------------------------
// ★ 여기에 이 코드를 추가하여 외부 라이브러리 버전만 강제로 낮춥니다.
// -------------------------------------------------------------
configurations.all {
    resolutionStrategy {
        // 안드로이드 37을 요구하는 최신 glance 패키지들을
        // 유저님의 현재 환경(안드로이드 36)에 맞는 안정 버전으로 강제 고정합니다.
        force("androidx.glance:glance-appwidget:1.1.0")
        force("androidx.glance:glance:1.1.0")
        force("androidx.compose.remote:remote-creation-android:1.0.0-alpha05")
    }
}