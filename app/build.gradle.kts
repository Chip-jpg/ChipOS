plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

// Release builds are signed only with the private key given in these environment variables, never
// with the debug key. Debug builds need none of them. See docs/release-signing.md.
val releaseKey = listOf(
    "CHIPOS_KEYSTORE_FILE",
    "CHIPOS_KEYSTORE_PASSWORD",
    "CHIPOS_KEY_ALIAS",
    "CHIPOS_KEY_PASSWORD",
).associateWith { providers.environmentVariable(it).getOrElse("") }

val releaseKeyProblems = buildList {
    releaseKey.filterValues { it.isBlank() }.keys.forEach { add("$it is not set") }
    val path = releaseKey.getValue("CHIPOS_KEYSTORE_FILE")
    if (path.isNotBlank() && !rootProject.file(path).isFile) {
        add("CHIPOS_KEYSTORE_FILE points to a file that does not exist: $path")
    }
}

android {
    namespace = "app.chipos.launcher"
    compileSdk = 34

    defaultConfig {
        applicationId = "app.chipos.launcher"
        // Fire OS 7 (3rd gen Fire TV Stick) is Android 9 = API 28. That is the tested target.
        minSdk = 28
        // Kept at 28 on purpose: Fire OS 7 is API 28, and a higher target would
        // require package-visibility permissions for the app list.
        targetSdk = 28
        versionCode = 1
        versionName = "0.1.0"
    }

    signingConfigs {
        if (releaseKeyProblems.isEmpty()) {
            create("release") {
                storeFile = rootProject.file(releaseKey.getValue("CHIPOS_KEYSTORE_FILE"))
                storePassword = releaseKey.getValue("CHIPOS_KEYSTORE_PASSWORD")
                keyAlias = releaseKey.getValue("CHIPOS_KEY_ALIAS")
                keyPassword = releaseKey.getValue("CHIPOS_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // Release builds are much faster than debug builds: Compose is slow in debug.
            // Null without a key; checkReleaseKey below then stops the build.
            signingConfig = signingConfigs.findByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }

    buildFeatures {
        compose = true
    }
    composeOptions {
        // Matches Kotlin 1.9.24.
        kotlinCompilerExtensionVersion = "1.5.14"
    }

    lint {
        // The low targetSdk is intentional (see above); this app is sideloaded, not on Google Play.
        disable += "ExpiredTargetSdkVersion"
        checkReleaseBuilds = false
    }

    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
        }
    }
}

// Without a signing config Gradle would quietly produce app-release-unsigned.apk, so stop instead.
val checkReleaseKey by tasks.registering {
    description = "Fails if the private release signing key is not configured."
    val problems = releaseKeyProblems
    doLast {
        if (problems.isNotEmpty()) {
            throw GradleException(
                "Release builds need the private signing key:\n" +
                    problems.joinToString("\n") { "  - $it" } +
                    "\nSee docs/release-signing.md. To build without a key, use assembleDebug.",
            )
        }
    }
}
tasks.configureEach {
    when (name) {
        "packageRelease", "packageReleaseBundle", "assembleRelease", "bundleRelease" -> dependsOn(checkReleaseKey)
        // Not a dependency, so checks that only compile release still work. Just fail early, before R8.
        "preReleaseBuild" -> mustRunAfter(checkReleaseKey)
    }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2024.09.00"))
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.activity:activity-compose:1.9.2")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.animation:animation")
    // Installs the precompiled startup profiles that ship inside the Compose libraries,
    // which makes the first launches noticeably quicker on a slow device.
    implementation("androidx.profileinstaller:profileinstaller:1.3.1")
}
