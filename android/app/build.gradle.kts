plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val preview = System.getenv("KA_GYI_PREMIUM_PREVIEW") == "true"
val keystore = System.getenv("KAGYI_UPLOAD_KEYSTORE")
android {
    namespace = "com.kagyi.ka_gyi"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.kagyi.ka_gyi"
        // CI test builds can coexist with earlier, differently signed APKs.

        if (preview) applicationIdSuffix = ".stabilitypreview"
        manifestPlaceholders["kaGyiLabel"] = if (preview) "Ka Gyi 1.4.1" else "Ka Gyi"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(23, flutter.minSdkVersion)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    if (preview) {
        packaging { jniLibs.useLegacyPackaging = true }
    }
    signingConfigs {
        if (!preview && keystore != null) {
            create("upload") {
                storeFile = file(keystore)
                storePassword = System.getenv("KAGYI_STORE_PASSWORD")
                keyAlias = System.getenv("KAGYI_KEY_ALIAS")
                keyPassword = System.getenv("KAGYI_KEY_PASSWORD")
            }
        }
    }
    buildTypes {
        release {
            signingConfig = if (preview) signingConfigs.getByName("debug")
                else signingConfigs.findByName("upload")
        }
    }
}

tasks.configureEach {
    if (name == "preReleaseBuild") {
        doFirst {
            check(preview || keystore != null) { "Production requires a private upload keystore" }
        }
    }
}

dependencies {
    implementation("com.android.billingclient:billing:8.0.0")
}

flutter {
    source = "../.."
}
