import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val keyProps = Properties().apply {
    val f = rootProject.file("keystore.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    namespace = "com.abaza.naqsh"
    compileSdk = 35

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.abaza.naqsh"
        minSdk = 24
        targetSdk = 35
        ndk { abiFilters += "arm64-v8a" }
        versionCode = 8
        versionName = "1.1.4"
    }

    signingConfigs {
        create("release") {
            storeFile = file(keyProps.getProperty("storeFile", "none.jks"))
            storePassword = keyProps.getProperty("storePassword", "")
            keyAlias = keyProps.getProperty("keyAlias", "")
            keyPassword = keyProps.getProperty("keyPassword", "")
        }
    }

    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    packaging {
        jniLibs {
            excludes += setOf("lib/armeabi-v7a/**", "lib/x86_64/**", "lib/x86/**")
        }
    }

    androidResources {
        noCompress += "onnx"
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            // R8 على شريحة بنواة واحدة بياخد أكتر من دقيقتين وما بيكملش في نافذة
            // أمر واحد، فالإصدار بيتحزّم بدون تقليص. الفرق حجم فقط.
            isMinifyEnabled = false
            isShrinkResources = false
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

dependencies {
    implementation("com.microsoft.onnxruntime:onnxruntime-android:1.22.0")
    implementation("com.google.android.gms:play-services-mlkit-subject-segmentation:16.0.0-beta1")
}

flutter {
    source = "../.."
}
