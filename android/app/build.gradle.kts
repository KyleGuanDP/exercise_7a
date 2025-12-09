plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // Flutter 插件必须在 Android 和 Kotlin 插件之后
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.camera_exercise"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    // ✅ 启用 Java 17 与 desugaring 支持
    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.example.camera_exercise"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // 使用调试签名配置以便 flutter run --release 能运行
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // ✅ Kotlin 标准库
    implementation("org.jetbrains.kotlin:kotlin-stdlib-jdk7")

    // ✅ 启用 Java 8+ 兼容支持
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")

    // ✅ Firebase 统一版本管理（BOM）
    implementation(platform("com.google.firebase:firebase-bom:33.2.0"))
    implementation("com.google.firebase:firebase-messaging")
    implementation("com.google.firebase:firebase-storage")

    // ✅ （Flutter Local Notifications 要求）自动支持通知通道
    // 不需要额外手动配置，flutter_local_notifications 直接调用系统 API 即可
}
