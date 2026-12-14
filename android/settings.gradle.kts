pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.0.1" apply false
    id("org.jetbrains.kotlin.android") version "2.3.20" apply false
}

// Flutter 3.44.5 skips Flutter compile tasks for a lone instrumentation assemble.
// Patrol builds the app first, then invokes this task separately. Request both
// tasks only for Patrol's exact debug instrumentation build; release builds and
// ordinary Flutter integration tests retain their existing task graphs.
// https://github.com/flutter/flutter/issues/189049
if (gradle.startParameter.projectProperties["patrol-enabled"] == "true" &&
    gradle.startParameter.taskNames == listOf(":app:assembleDebugAndroidTest")) {
    gradle.startParameter.setTaskNames(
        listOf(":app:assembleDebug", ":app:assembleDebugAndroidTest")
    )
}

include(":app")
