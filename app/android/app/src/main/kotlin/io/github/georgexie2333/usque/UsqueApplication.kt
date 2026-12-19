package io.github.georgexie2333.usque

import android.app.Application
import com.evolith.vpn.CrashLogger

class UsqueApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        CrashLogger.install(this, "ui")
        CrashLogger.note("UsqueApplication: reclaim")
        UiProcessReclaimer.install(this)
        CrashLogger.note("UsqueApplication: ready")
    }
}
