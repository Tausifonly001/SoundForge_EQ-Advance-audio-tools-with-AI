import java.io.File
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Optional release signing loaded from android/key.properties (gitignored; generated in CI from GitHub Secrets).
// Falls back to debug signing locally when key.properties is absent, but fails loudly if partially configured.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
var resolvedReleaseStoreFile: File? = null
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
    val storePath = keystoreProperties.getProperty("storeFile")?.trim().orEmpty()
    val storePassword = keystoreProperties.getProperty("storePassword")?.trim().orEmpty()
    val keyAlias = keystoreProperties.getProperty("keyAlias")?.trim().orEmpty()
    val keyPassword = keystoreProperties.getProperty("keyPassword")?.trim().orEmpty()
    if (storePath.isEmpty() || storePassword.isEmpty() || keyAlias.isEmpty() || keyPassword.isEmpty()) {
        throw GradleException(
            "key.properties is incomplete. Required keys: storeFile, storePassword, keyAlias, keyPassword."
        )
    }
    val candidate = File(storePath)
    val storeFileObj = if (candidate.isAbsolute) candidate else rootProject.file(storePath)
    if (!storeFileObj.exists()) {
        throw GradleException("Release keystore file not found at: ${storeFileObj.absolutePath}")
    }
    resolvedReleaseStoreFile = storeFileObj
}

android {
    namespace = "com.soundforge.eq.soundforge_mobile"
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
        applicationId = "com.soundforge.eq.soundforge_mobile"
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    signingConfigs {
        if (resolvedReleaseStoreFile != null) {
            create("release") {
                storeFile = resolvedReleaseStoreFile
                storePassword = keystoreProperties.getProperty("storePassword").trim()
                keyAlias = keystoreProperties.getProperty("keyAlias").trim()
                keyPassword = keystoreProperties.getProperty("keyPassword").trim()
            }
        }
    }

    buildTypes {
        release {
            // Uses release keystore when android/key.properties is configured; falls back to debug signing locally.
            signingConfig = if (resolvedReleaseStoreFile != null) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

dependencies {
    androidTestImplementation("junit:junit:4.13.2")
    androidTestImplementation("androidx.test:runner:1.7.0")
    androidTestImplementation("androidx.test:core:1.7.0")
    androidTestImplementation("androidx.test.ext:junit:1.3.0")
}

flutter {
    source = "../.."
}
