// SPDX-License-Identifier: GPL-3.0-or-later
group = "app.lubio.widget"
version = "1.0"

plugins {
    id("com.android.library")
}

android {
    namespace = "app.lubio.widget"
    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        minSdk = 24
    }
}
