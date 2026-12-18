import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Cheia fixă de semnare (android/key.properties + fișierul .jks), pusă de
// GitHub Actions din secretele repo-ului. Fără ea, APK-ul se semnează cu cheia
// de test, care diferă de la un build la altul.
val cheie = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
val areCheie = cheie.getProperty("storeFile") != null

android {
    namespace = "ro.legaltech.legal_management_app"
    // flutter_local_notifications cere minimum 37.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Cerut de flutter_local_notifications.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "ro.legaltech.legal_management_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (areCheie) {
            create("release") {
                storeFile = file(cheie.getProperty("storeFile"))
                storePassword = cheie.getProperty("storePassword")
                keyAlias = cheie.getProperty("keyAlias")
                keyPassword = cheie.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (areCheie) "release" else "debug")
            // Reguli R8 suplimentare (ML Kit: scripturi OCR neincluse).
            proguardFiles("proguard-rules.pro")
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
