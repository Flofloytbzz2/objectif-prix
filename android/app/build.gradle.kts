plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "com.objectifprix.app"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.objectifprix.app"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "3.0"
        buildConfigField("String", "SUPABASE_URL", "\"https://hdznumbhecftilkjtlqw.supabase.co\"")
        buildConfigField("String", "SUPABASE_PUBLIC_KEY", "\"sb_publishable_wRHIur-6OqVgC8evpU3pBw_iYpmLvGP\"")
    }

    buildFeatures { compose = true; buildConfig = true }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2024.12.01"))
    implementation("androidx.activity:activity-compose:1.10.0")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.8.7")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
    debugImplementation("androidx.compose.ui:ui-tooling")
}
