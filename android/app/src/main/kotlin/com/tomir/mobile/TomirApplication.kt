package com.tomir.mobile

import android.app.Application

class TomirApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        try {
            val clazz = Class.forName("com.yandex.mapkit.MapKitFactory")
            val method = clazz.getMethod("setApiKey", String::class.java)
            method.invoke(null, "353308a4-a6d1-426c-abfd-e7cc3d03798d")
        } catch (_: Throwable) {
        }
    }
}
