// 1. 맨 윗부분에 필요한 라이브러리를 추가(import) 했습니다.
import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// 2. 에러가 나던 코드를 안전한 방식으로 변경했습니다.
val env = Properties()
val envFile = rootProject.file("../.env")
if (envFile.exists()) {
    env.load(FileInputStream(envFile))
}
val googleMapsApiKey = env.getProperty("GOOGLE_MAPS_API_KEY") ?: ""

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
        manifestPlaceholders["googleMapsApiKey"] = googleMapsApiKey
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

dependencies {
    implementation(platform("org.jetbrains.kotlin:kotlin-bom:1.8.0"))
}

configurations.all {
    resolutionStrategy {
        force("androidx.glance:glance-appwidget:1.1.0")
        force("androidx.glance:glance:1.1.0")
        force("androidx.compose.remote:remote-creation-android:1.0.0-alpha05")
    }
}