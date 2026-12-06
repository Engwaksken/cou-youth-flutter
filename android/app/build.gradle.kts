import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing: create android/key.properties (git-ignored) with
//   storePassword=...
//   keyPassword=...
//   keyAlias=upload
//   storeFile=C:/path/to/upload-keystore.jks
val keystorePropertiesFile = rootProject.file("key.properties")
if (!keystorePropertiesFile.exists()) {
    throw GradleException(
        "Missing android/key.properties. Configure the Play Console upload keystore before " +
            "building a release; release bundles must not be signed with the debug key."
    )
}
val keystoreProperties = Properties().apply {
    load(FileInputStream(keystorePropertiesFile))
}

val requiredSigningProperties = listOf("keyAlias", "keyPassword", "storeFile", "storePassword")
val missingSigningProperties = requiredSigningProperties.filter {
    keystoreProperties.getProperty(it).isNullOrBlank()
}
if (missingSigningProperties.isNotEmpty()) {
    throw GradleException(
        "Missing ${missingSigningProperties.joinToString()} in android/key.properties."
    )
}

android {
    namespace = "org.churchofuganda.youth"

    // Explicitly compile against Android 37. Android 12 splash-screen resources
    // use framework attributes introduced in API 31 (for example
    // android:postSplashScreenTheme), so compiling with an older SDK causes
    // Android resource linking to fail even when the device itself is newer.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "org.churchofuganda.youth"
        minSdk = flutter.minSdkVersion
        targetSdk = 37
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = file(keystoreProperties.getProperty("storeFile"))
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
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

dependencies {
    // enableEdgeToEdge() in MainActivity.
    implementation("androidx.activity:activity-ktx:1.13.0")
}
