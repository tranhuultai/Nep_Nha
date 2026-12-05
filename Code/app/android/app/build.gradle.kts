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

    // Story 10.1: khóa upload đọc từ biến môi trường (CI lấy từ GitHub Secrets), không commit khóa.
    // Viết thẳng ở đây thay cho signing.gradle.kts: lint của AGP lỗi nội bộ khi phân tích một
    // script .kts thứ hai trong module (findFirCompiledSymbol), làm hỏng bundleRelease.
    val upload = listOf(
        "NEPNHA_UPLOAD_STORE_FILE",
        "NEPNHA_UPLOAD_STORE_PASSWORD",
        "NEPNHA_UPLOAD_KEY_ALIAS",
        "NEPNHA_UPLOAD_KEY_PASSWORD",
    ).map { System.getenv(it).orEmpty() }
    if (upload.all { it.isNotEmpty() }) {
        signingConfigs.create("upload") {
            storeFile = file(upload[0])
            storePassword = upload[1]
            keyAlias = upload[2]
            keyPassword = upload[3]
        }
    }

    buildTypes {
        release {
            // Thiếu biến NEPNHA_UPLOAD_* thì ký debug để build cục bộ chạy được.
            signingConfig = signingConfigs.findByName("upload") ?: signingConfigs.getByName("debug")
        }
    }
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
