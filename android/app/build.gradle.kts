import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

// Firma de release: android/key.properties (fuera del repo) con
// storeFile, storePassword, keyAlias y keyPassword. Sin ese archivo el release
// se firma con la clave debug y Gradle lo advierte; nunca se publica así.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val hasReleaseKeystore = keystoreProperties.getProperty("storeFile") != null

// Edición de tienda: `flutter build appbundle --dart-define=NB_STORE=true`. Flutter
// pasa las definiciones a Gradle en base64; con NB_STORE=true el release fusiona
// src/tienda/AndroidManifest.xml, que retira los permisos del actualizador directo.
val edicionTienda: Boolean = (project.findProperty("dart-defines") as String?)
    ?.split(",")
    ?.any { String(Base64.getDecoder().decode(it)) == "NB_STORE=true" } == true

android {
    namespace = "com.nb.selfcare"
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.nb.selfcare"
        minSdk = 26
        targetSdk = 36
        // Versión desde pubspec.yaml (version: X.Y.Z+N).
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    sourceSets {
        getByName("release") {
            if (edicionTienda) manifest.srcFile("src/tienda/AndroidManifest.xml")
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                logger.warn("NB SelfCare: android/key.properties no existe; el release se firma con la clave debug.")
                signingConfigs.getByName("debug")
            }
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
    implementation("androidx.core:core-ktx:1.17.0")
    implementation("androidx.annotation:annotation:1.9.1")
    implementation("androidx.activity:activity-ktx:1.13.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.11.0")
    implementation("androidx.health.connect:connect-client:1.1.0")
    implementation("androidx.work:work-runtime-ktx:2.12.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.11.0")

    testImplementation("junit:junit:4.13.2")
}


// El APK universal es el que se publica. `flutter build apk --split-per-abi`
// numera cada APK por ABI como abi * 1000 + versionCode (arm64-v8a = 2000 + n,
// x86_64 = 4000 + n). Sin este ajuste el universal quedaria por debajo y Android
// rechazaria actualizar a el desde un APK por ABI (INSTALL_FAILED_VERSION_DOWNGRADE).
// Con 10000 + n el universal siempre gana y sigue creciendo con cada version.
androidComponents {
    onVariants { variant ->
        variant.outputs
            .filter { it.filters.isEmpty() }
            .forEach { it.versionCode.set(10000 + flutter.versionCode) }
    }
}
