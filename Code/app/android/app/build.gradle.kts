plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "vn.nepnha.app"
    // targetSdk 36 theo story 1.1 / architecture §11. compileSdk 37 vì
    // flutter_local_notifications 23.0.4 và androidx.core 1.19.0 bắt buộc
    // (checkAarMetadata). Người dùng duyệt 30/11/2026.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications cần core library desugaring.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Không đổi được sau khi lên Play (đã chốt với TV1, H-005 mục 5).
        applicationId = "vn.nepnha.app"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // Mặc định ký debug để build cục bộ chạy được. Khóa phát hành
            // nằm trong signing.gradle.kts (story 10.1, đọc từ biến môi trường).
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

// Story 10.1: cấu hình ký bản phát hành, chỉ áp dụng khi file tồn tại.
if (file("signing.gradle.kts").exists()) {
    apply(from = "signing.gradle.kts")
}

// Firebase (story 1.4): google-services.json do người dùng đặt, không commit.
// Không có file thì bỏ qua plugin để CI và máy chưa cấu hình vẫn build được.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
