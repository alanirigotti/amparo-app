
import java.util.Properties
import java.security.KeyStore
import java.security.cert.X509Certificate
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")

if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

android {
    namespace = "com.projetoamparo.app"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }


    defaultConfig {
        applicationId = "com.projetoamparo.app"

        // Preserve Android 7.0+ support from Flutter 3.41.5.
        minSdk = 24
        targetSdk = 36

        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = keystoreProperties
                .getProperty("storeFile")?.let { file(it) }
            storePassword = keystoreProperties
                .getProperty("storePassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

// Validate only release tasks: debug and tests do not need upload credentials.
val validateReleaseSigning by tasks.registering {
    doLast {
        val required = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        check(required.all { !keystoreProperties.getProperty(it).isNullOrBlank() }) {
            "Configure android/key.properties with the upload key (see README.md)."
        }
        check(file(keystoreProperties.getProperty("storeFile")).isFile) {
            "Upload keystore not found. Paths are relative to android/app; do not generate a replacement key."
        }
        check(keystoreProperties.getProperty("keyAlias") != "androiddebugkey") {
            "Release must use the upload key, never the Android debug key."
        }
        val uploadStore = KeyStore.getInstance(
            file(keystoreProperties.getProperty("storeFile")),
            keystoreProperties.getProperty("storePassword").toCharArray()
        )
        val certificate = uploadStore.getCertificate(keystoreProperties.getProperty("keyAlias"))
            as? X509Certificate
        check(certificate != null &&
            !certificate.subjectX500Principal.name.contains("CN=Android Debug", ignoreCase = true)) {
            "Release requires a valid upload certificate, not an Android debug certificate."
        }
    }
}
tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    dependsOn(validateReleaseSigning)
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget = JvmTarget.JVM_17
    }
}
