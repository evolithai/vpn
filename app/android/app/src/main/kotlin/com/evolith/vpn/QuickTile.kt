package com.evolith.vpn

import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.VpnService
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger
import android.os.RemoteException
import android.os.SystemClock
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.util.Log
import io.github.georgexie2333.usque.QuickSettingsTileState
import io.github.georgexie2333.usque.ServiceSnapshotState
import io.github.georgexie2333.usque.UsqueVpnService
import org.json.JSONObject
import java.io.File

/**
 * Unified Quick Settings tile: connects or disconnects the user's last active
 * engine (`evolith` or `electron`) seamlessly, ensuring the two engines never
 * run concurrently.
 */
class QuickTile : TileService() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var activeConnection: ServiceConnection? = null
    private var activeTimeout: Runnable? = null
    private var nextRequestId = 1
    private var lastClickElapsed = 0L

    override fun onStartListening() {
        super.onStartListening()
        if (CoreService.on) {
            setTileActive(true)
            return
        }
        val vpnTransport = isSystemVpnActive(this)
        if (!vpnTransport) {
            // Fast path: no VPN is active, avoid spawning the :vpn process just to observe.
            setTileActive(false)
            return
        }
        if (isElectronMode(this)) {
            sendElectronControl(UsqueVpnService.MSG_TILE_SNAPSHOT, openAppOnFailure = false)
        } else {
            setTileActive(CoreService.on)
        }
    }

    override fun onClick() {
        super.onClick()
        val now = SystemClock.elapsedRealtime()
        if (lastClickElapsed != 0L && now - lastClickElapsed < 600L) return
        lastClickElapsed = now

        val evolithOn = CoreService.on
        val vpnTransport = isSystemVpnActive(this)

        // If any VPN is currently active, disconnect cleanly (and stop both engines
        // so Evolith and Electron can never get stuck running together).
        if (evolithOn || vpnTransport) {
            cancelActiveRequest()
            setTileActive(false)
            if (evolithOn) {
                CoreService.turnOff(this)
            }
            if (vpnTransport || isElectronMode(this)) {
                stopElectronService()
            }
            return
        }

        // Otherwise connect using the user's last selected engine mode.
        if (isElectronMode(this)) {
            if (VpnService.prepare(this) != null) {
                setTileActive(false)
                openApp(connect = true)
                return
            }
            if (CoreService.on) {
                CoreService.turnOff(this)
            }
            setTileActive(true)
            sendElectronControl(UsqueVpnService.MSG_TILE_TOGGLE, openAppOnFailure = true)
            return
        }

        if (CoreService.usesVpn(this) && VpnService.prepare(this) != null) {
            setTileActive(false)
            openApp()
            return
        }

        setTileActive(true)
        try {
            CoreService.turnOn(this)
        } catch (e: Exception) {
            Log.w("QuickTile", "starting CoreService failed; opening the app", e)
            setTileActive(false)
            openApp()
        }
    }

    override fun onDestroy() {
        cancelActiveRequest()
        super.onDestroy()
    }

    private fun setTileActive(active: Boolean) {
        val tile = qsTile ?: return
        tile.state = if (active) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.updateTile()
    }

    private fun stopElectronService() {
        runCatching {
            startService(
                Intent(this, UsqueVpnService::class.java)
                    .setAction(UsqueVpnService.ACTION_DISCONNECT),
            )
        }
    }

    private fun renderElectron(state: QuickSettingsTileState.Presentation) {
        val tile = qsTile ?: return
        tile.state = when (state.state) {
            QuickSettingsTileState.State.ACTIVE -> Tile.STATE_ACTIVE
            QuickSettingsTileState.State.INACTIVE -> Tile.STATE_INACTIVE
            QuickSettingsTileState.State.UNAVAILABLE -> Tile.STATE_UNAVAILABLE
        }
        tile.updateTile()
    }

    private fun sendElectronControl(what: Int, openAppOnFailure: Boolean) {
        cancelActiveRequest()
        val requestId = nextRequestId++
        val connection = object : ServiceConnection {
            override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
                if (activeConnection !== this || binder == null) {
                    if (binder == null) onControlFailure(this, openAppOnFailure)
                    return
                }
                val replyMessenger = Messenger(
                    Handler(Looper.getMainLooper()) { reply ->
                        if (
                            activeConnection !== this ||
                            reply.what != UsqueVpnService.MSG_SNAPSHOT ||
                            reply.arg1 != requestId
                        ) {
                            return@Handler false
                        }
                        val snapshot = Bundle(reply.data)
                        finishRequest(this)
                        handleElectronSnapshot(snapshot, openAppOnFailure)
                        true
                    },
                )
                try {
                    Messenger(binder).send(
                        Message.obtain(null, what).apply {
                            arg1 = requestId
                            replyTo = replyMessenger
                        },
                    )
                } catch (_: RemoteException) {
                    onControlFailure(this, openAppOnFailure)
                }
            }

            override fun onServiceDisconnected(name: ComponentName?) {
                onControlFailure(this, openAppOnFailure)
            }

            override fun onBindingDied(name: ComponentName?) {
                onControlFailure(this, openAppOnFailure)
            }

            override fun onNullBinding(name: ComponentName?) {
                onControlFailure(this, openAppOnFailure)
            }
        }
        activeConnection = connection

        val bound = runCatching {
            bindService(
                Intent(this, UsqueVpnService::class.java)
                    .setAction(UsqueVpnService.ACTION_CONTROL),
                connection,
                Context.BIND_AUTO_CREATE,
            )
        }.getOrDefault(false)
        if (!bound) {
            onControlFailure(connection, openAppOnFailure)
            return
        }
        val timeout = Runnable {
            if (activeConnection === connection) {
                onControlFailure(connection, openAppOnFailure)
            }
        }
        activeTimeout = timeout
        mainHandler.postDelayed(timeout, 2_500L)
    }

    private fun handleElectronSnapshot(snapshot: Bundle, openAppOnFailure: Boolean) {
        val controlError = snapshot.getString("control_error_code")
        if (controlError != null) {
            renderElectron(QuickSettingsTileState.inactive("open_app"))
            // The app can fix a missing WARP identity or the last profile, then
            // finish the connection the tile started.
            if (openAppOnFailure) openApp(connect = true)
            return
        }
        renderElectron(
            QuickSettingsTileState.fromSnapshot(
                snapshot.getString(ServiceSnapshotState.WireKeys.PHASE),
                snapshot.getBoolean(UsqueVpnService.TILE_VPN_ACTIVE),
            ),
        )
    }

    private fun onControlFailure(connection: ServiceConnection, openAppOnFailure: Boolean) {
        if (activeConnection !== connection) return
        finishRequest(connection)
        renderElectron(QuickSettingsTileState.inactive("open_app"))
        if (openAppOnFailure) openApp(connect = true)
    }

    private fun finishRequest(connection: ServiceConnection) {
        activeTimeout?.let(mainHandler::removeCallbacks)
        activeTimeout = null
        if (activeConnection === connection) {
            activeConnection = null
        }
        runCatching { unbindService(connection) }
    }

    private fun cancelActiveRequest() {
        activeConnection?.let(::finishRequest)
    }

    private fun openApp(connect: Boolean = false) {
        val intent =
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                .putExtra(EXTRA_TILE_CONNECT, connect)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startActivityAndCollapse(PendingIntent.getActivity(this, 0, intent, PendingIntent.FLAG_IMMUTABLE))
        } else {
            @Suppress("DEPRECATION", "StartActivityAndCollapseDeprecated")
            startActivityAndCollapse(intent)
        }
    }

    companion object {
        /** Set when the app opens because a tile connection needs setup first. */
        const val EXTRA_TILE_CONNECT = "evolith.tile_connect"

        fun isElectronMode(context: Context): Boolean = runCatching {
            val candidates = listOf(
                File(CoreService.dataDir(context), "app-settings.json"),
                File(context.filesDir, "app-settings.json"),
            )
            val file = candidates.firstOrNull { it.isFile } ?: return false
            JSONObject(file.readText()).optString("engine_mode") == "electron"
        }.getOrDefault(false)

        fun isSystemVpnActive(context: Context): Boolean = runCatching {
            val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
            @Suppress("DEPRECATION")
            cm.allNetworks.any { net ->
                cm.getNetworkCapabilities(net)?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true
            }
        }.getOrDefault(false)

        /** Asks the system to show the tile's state again. */
        fun refresh(context: Context) {
            TileService.requestListeningState(context, ComponentName(context, QuickTile::class.java))
        }
    }
}
