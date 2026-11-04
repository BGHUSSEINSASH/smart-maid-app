import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// قراءة مفاتيح التوقيع من ملف خارج git — الإصدار التجريبي يُبنى بدونها.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.shaghalti.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    defaultConfig {
        applicationId = "com.shaghalti.app"
        // قيم مثبّتة بوضوح لمتطلبات Play (G3): targetSdk 36 الحالي،
        // minSdk 24 حسب افتراضات Flutter.
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias     = keystoreProperties["keyAlias"]     as String? ?: "upload"
            keyPassword  = keystoreProperties["keyPassword"]  as String? ?: ""
            // storeFile في key.properties نسبي إلى android/ — rootProject.file يحله صح.
            storeFile    = keystoreProperties["storeFile"]
                ?.let { rootProject.file(it as String) }
                ?: rootProject.file("upload-keystore.jks")
            storePassword = keystoreProperties["storePassword"] as String? ?: ""
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

flutter {
    source = "../.."
}
