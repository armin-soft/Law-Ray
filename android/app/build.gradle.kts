// The legacy Android DSL remains enabled for third-party Flutter plugins.
// Remove this compatibility suppression when all plugins support the new DSL.
@file:Suppress("DEPRECATION", "DEPRECATION_ERROR")

import java.util.Properties
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("dev.flutter.flutter-gradle-plugin")
}
val signingProperties = Properties()
val signingFile = rootProject.file("key.properties")
if (signingFile.exists()) signingFile.inputStream().use { signingProperties.load(it) }
val releaseRequested = gradle.startParameter.taskNames.any { it.contains("release", ignoreCase = true) }
if (releaseRequested) {
    require(signingFile.exists()) { "Release signing is required. Configure android/key.properties locally or owner-managed Actions Secrets. See docs/RELEASE_SECURITY.md." }
    for (property in listOf("storeFile", "storePassword", "keyAlias", "keyPassword")) {
        require(!signingProperties.getProperty(property).isNullOrBlank()) { "Missing release signing property: $property" }
    }
    require(file(signingProperties.getProperty("storeFile")).isFile) { "Release keystore file does not exist." }
}

android {
    namespace = "ir.partoveghanoun.app"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    defaultConfig {
        applicationId = "ir.partoveghanoun.app"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }
    signingConfigs {
        if (signingFile.exists()) create("release") {
            keyAlias = signingProperties.getProperty("keyAlias")
            keyPassword = signingProperties.getProperty("keyPassword")
            storeFile = file(signingProperties.getProperty("storeFile"))
            storePassword = signingProperties.getProperty("storePassword")
        }
    }
    buildTypes {
        release {
            isDebuggable = false
            isJniDebuggable = false
            if (signingFile.exists()) signingConfig = signingConfigs.getByName("release")
            // No debug signing for production. Configure local key.properties to distribute.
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
flutter { source = "../.." }
