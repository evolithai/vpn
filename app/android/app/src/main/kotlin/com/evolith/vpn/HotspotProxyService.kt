package com.evolith.vpn

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.wifi.WifiManager
import android.os.Build
import android.os.IBinder
import android.util.Base64
import android.util.Log
import java.io.BufferedInputStream
import java.io.EOFException
import java.io.InputStream
import java.io.OutputStream
import java.net.BindException
import java.net.Inet4Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.NetworkInterface
import java.net.ServerSocket
import java.net.Socket
import java.nio.charset.StandardCharsets
import java.util.Collections
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong

/**
 * Foreground proxy forwarder that shares the active VPN connection over the
 * device's Wi-Fi / USB hotspot without root.
 *
 * Binds ONLY to the hotspot interface IP (never 0.0.0.0) and forwards every
 * SOCKS5 / HTTP CONNECT request strictly into the active VPN's local listener.
 * If the VPN or hotspot drops, active sockets are closed immediately to prevent
 * traffic leaks.
 */
class HotspotProxyService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopSharing("stopped")
            return START_NOT_STICKY
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        stopSharing("destroyed")
        super.onDestroy()
    }

    companion object {
        private const val TAG = "HotspotProxy"
        private const val CHANNEL_ID = "evolith_hotspot"
        private const val NOTIFICATION_ID = 2048
        const val ACTION_STOP = "com.evolith.vpn.HOTSPOT_STOP"

        data class HotspotInterface(
            val active: Boolean,
            val ifaceName: String,
            val ip: String,
            val prefixLength: Int,
        )

        data class ClientStats(
            val ip: String,
            val activeConns: AtomicLong = AtomicLong(0),
            val rxBytes: AtomicLong = AtomicLong(0),
            val txBytes: AtomicLong = AtomicLong(0),
            @Volatile var lastSeenMs: Long = System.currentTimeMillis(),
        )

        @Volatile var running = false
            private set
        @Volatile var status = "inactive" // inactive, preparing, running, error
            private set
        @Volatile var lastError: String? = null
            private set
        @Volatile var boundIp: String = ""
            private set
        @Volatile var activeSocksPort: Int = 0
            private set
        @Volatile var activeHttpPort: Int = 0
            private set
        @Volatile var rxBps: Long = 0
            private set
        @Volatile var txBps: Long = 0
            private set

        private val totalRx = AtomicLong(0)
        private val totalTx = AtomicLong(0)
        private var prevRx: Long = 0
        private var prevTx: Long = 0

        private val clients = ConcurrentHashMap<String, ClientStats>()
        private val blockedIps = ConcurrentHashMap.newKeySet<String>()
        private val activeSockets = Collections.newSetFromMap(ConcurrentHashMap<Socket, Boolean>())

        @Volatile private var socksServer: ServerSocket? = null
        @Volatile private var httpServer: ServerSocket? = null
        @Volatile private var workerPool = Executors.newCachedThreadPool()
        @Volatile private var watchdog: ScheduledExecutorService? = null
        private val stopping = AtomicBoolean(false)

        @Volatile private var cfgUpstreamHost = "127.0.0.1"
        @Volatile private var cfgUpstreamPort = 0
        @Volatile private var cfgAuthEnabled = false
        @Volatile private var cfgUsername = ""
        @Volatile private var cfgPassword = ""
        @Volatile private var cfgAutoStopVpn = true
        @Volatile private var cfgAutoStopHotspot = true
        @Volatile private var cfgEngineMode = "evolith"
        @Volatile private var cfgPrefixLen = 24

        fun detectHotspot(context: Context): HotspotInterface {
            val apEnabled = isWifiApEnabled(context)
            try {
                val ifaces = NetworkInterface.getNetworkInterfaces() ?: return HotspotInterface(false, "", "", 24)
                var fallbackAp: HotspotInterface? = null
                for (iface in Collections.list(ifaces)) {
                    if (!iface.isUp || iface.isLoopback || iface.isVirtual) continue
                    val name = iface.name.lowercase()
                    if (name.startsWith("tun") || name.startsWith("ppp") || name.startsWith("rmnet") || name.startsWith("ccmni")) {
                        continue
                    }
                    val isApName = name.startsWith("ap") || name.startsWith("swlan") || name == "wlan1" || name == "wlan2" || name.startsWith("rndis") || name.startsWith("usb")
                    for (ia in iface.interfaceAddresses) {
                        val addr = ia.address
                        if (addr is Inet4Address && !addr.isLoopbackAddress && addr.isSiteLocalAddress) {
                            val ip = addr.hostAddress ?: continue
                            val isApSubnet = ip.startsWith("192.168.43.") ||
                                ip.startsWith("192.168.49.") ||
                                ip.startsWith("192.168.137.") ||
                                ip.startsWith("172.20.10.") ||
                                ip.startsWith("10.42.0.")
                            if (isApName || isApSubnet) {
                                return HotspotInterface(true, iface.name, ip, ia.networkPrefixLength.toInt())
                            }
                            if (apEnabled && name.startsWith("wlan") && fallbackAp == null) {
                                fallbackAp = HotspotInterface(true, iface.name, ip, ia.networkPrefixLength.toInt())
                            }
                        }
                    }
                }
                if (fallbackAp != null) return fallbackAp
            } catch (e: Exception) {
                Log.w(TAG, "detectHotspot failed", e)
            }
            return HotspotInterface(false, "", "", 24)
        }

        private fun isWifiApEnabled(context: Context): Boolean = runCatching {
            val wm = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
            val m = wm.javaClass.getDeclaredMethod("getWifiApState")
            m.isAccessible = true
            val state = m.invoke(wm) as Int
            state == 13 || state == 3 // WIFI_AP_STATE_ENABLED (13 on Android, 3 on older)
        }.getOrDefault(false)

        @Volatile private var appCtx: Context? = null

        fun isVpnActive(context: Context?, engineMode: String): Boolean {
            if (engineMode == "electron") {
                val ctx = context ?: appCtx ?: return false
                return runCatching {
                    val cm = ctx.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
                    cm.allNetworks.any { net ->
                        cm.getNetworkCapabilities(net)?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true
                    }
                }.getOrDefault(false)
            }
            return CoreService.on && mobile.Mobile.running()
        }

        @Synchronized
        fun startSharing(
            context: Context,
            engineMode: String,
            socksEnabled: Boolean,
            socksPort: Int,
            httpEnabled: Boolean,
            httpPort: Int,
            authEnabled: Boolean,
            username: String,
            password: String,
            autoStopVpn: Boolean,
            autoStopHotspot: Boolean,
            electronUpstreamPort: Int,
        ): Map<String, Any?> {
            appCtx = context.applicationContext
            if (running) {
                return stateMap(context)
            }
            stopping.set(false)
            status = "preparing"
            lastError = null

            val hs = detectHotspot(context)
            if (!hs.active || hs.ip.isEmpty()) {
                status = "error"
                lastError = "HOTSPOT_OFF"
                return stateMap(context)
            }

            if (!isVpnActive(context, engineMode)) {
                status = "error"
                lastError = "VPN_NOT_CONNECTED"
                return stateMap(context)
            }

            val upstreamAddr = if (engineMode == "electron") {
                if (electronUpstreamPort <= 0) {
                    status = "error"
                    lastError = "UPSTREAM_PROXY_UNAVAILABLE"
                    return stateMap(context)
                }
                "127.0.0.1:$electronUpstreamPort"
            } else {
                mobile.Mobile.proxyAddress()
            }
            val parts = upstreamAddr.split(":")
            val upHost = if (parts.size >= 2) parts[0].ifEmpty { "127.0.0.1" } else "127.0.0.1"
            val upPort = parts.lastOrNull()?.toIntOrNull() ?: 0
            if (upPort <= 0) {
                status = "error"
                lastError = "UPSTREAM_PROXY_UNAVAILABLE"
                return stateMap(context)
            }

            if (!socksEnabled && !httpEnabled) {
                status = "error"
                lastError = "NO_PROTOCOL_ENABLED"
                return stateMap(context)
            }

            val bindAddr = InetAddress.getByName(hs.ip)
            var sSrv: ServerSocket? = null
            var hSrv: ServerSocket? = null
            try {
                if (socksEnabled) {
                    sSrv = ServerSocket().apply {
                        reuseAddress = true
                        bind(InetSocketAddress(bindAddr, socksPort), 64)
                    }
                }
                if (httpEnabled) {
                    hSrv = ServerSocket().apply {
                        reuseAddress = true
                        bind(InetSocketAddress(bindAddr, httpPort), 64)
                    }
                }
            } catch (e: BindException) {
                runCatching { sSrv?.close() }
                runCatching { hSrv?.close() }
                status = "error"
                lastError = "PORT_IN_USE"
                return stateMap(context)
            } catch (e: Exception) {
                runCatching { sSrv?.close() }
                runCatching { hSrv?.close() }
                status = "error"
                lastError = e.message ?: "BIND_FAILED"
                return stateMap(context)
            }

            cfgEngineMode = engineMode
            cfgUpstreamHost = upHost
            cfgUpstreamPort = upPort
            cfgAuthEnabled = authEnabled
            cfgUsername = username
            cfgPassword = password
            cfgAutoStopVpn = autoStopVpn
            cfgAutoStopHotspot = autoStopHotspot
            cfgPrefixLen = hs.prefixLength

            boundIp = hs.ip
            activeSocksPort = if (socksEnabled) socksPort else 0
            activeHttpPort = if (httpEnabled) httpPort else 0
            socksServer = sSrv
            httpServer = hSrv
            totalRx.set(0)
            totalTx.set(0)
            prevRx = 0
            prevTx = 0
            rxBps = 0
            txBps = 0
            clients.clear()

            if (workerPool.isShutdown) {
                workerPool = Executors.newCachedThreadPool()
            }
            running = true
            status = "running"

            val svcIntent = Intent(context, HotspotProxyService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(svcIntent)
            } else {
                context.startService(svcIntent)
            }

            sSrv?.let { srv -> workerPool.execute { acceptLoop(srv, isSocks = true) } }
            hSrv?.let { srv -> workerPool.execute { acceptLoop(srv, isSocks = false) } }

            startWatchdog(context.applicationContext)
            return stateMap(context)
        }

        @Synchronized
        fun stopSharing(reason: String = "stopped") {
            if (!running && socksServer == null && httpServer == null) {
                status = "inactive"
                return
            }
            stopping.set(true)
            running = false
            runCatching { socksServer?.close() }
            runCatching { httpServer?.close() }
            socksServer = null
            httpServer = null
            watchdog?.shutdownNow()
            watchdog = null
            for (s in activeSockets) {
                runCatching { s.close() }
            }
            activeSockets.clear()
            clients.clear()
            rxBps = 0
            txBps = 0
            activeSocksPort = 0
            activeHttpPort = 0
            boundIp = ""
            status = if (reason == "stopped" || reason == "destroyed") "inactive" else "error"
        }

        fun blockClient(ip: String, block: Boolean) {
            if (block) {
                blockedIps.add(ip)
                for (s in activeSockets) {
                    if (s.inetAddress?.hostAddress == ip) {
                        runCatching { s.close() }
                    }
                }
            } else {
                blockedIps.remove(ip)
            }
        }

        fun stateMap(context: Context): Map<String, Any?> {
            val hs = detectHotspot(context)
            val clientList = clients.values.map { c ->
                mapOf(
                    "ip" to c.ip,
                    "active_conns" to c.activeConns.get(),
                    "rx_bytes" to c.rxBytes.get(),
                    "tx_bytes" to c.txBytes.get(),
                    "blocked" to blockedIps.contains(c.ip),
                )
            }
            return mapOf(
                "running" to running,
                "status" to status,
                "error" to lastError,
                "hotspot_active" to hs.active,
                "hotspot_ip" to (if (running) boundIp else hs.ip),
                "hotspot_iface" to hs.ifaceName,
                "socks_port" to activeSocksPort,
                "http_port" to activeHttpPort,
                "rx_bps" to rxBps,
                "tx_bps" to txBps,
                "rx_bytes" to totalRx.get(),
                "tx_bytes" to totalTx.get(),
                "clients" to clientList,
            )
        }

        private fun startWatchdog(appContext: Context) {
            watchdog?.shutdownNow()
            val exec = Executors.newSingleThreadScheduledExecutor()
            watchdog = exec
            exec.scheduleAtFixedRate({
                if (!running) return@scheduleAtFixedRate
                val curRx = totalRx.get()
                val curTx = totalTx.get()
                rxBps = ((curRx - prevRx).coerceAtLeast(0)) / 2
                txBps = ((curTx - prevTx).coerceAtLeast(0)) / 2
                prevRx = curRx
                prevTx = curTx

                if (cfgAutoStopVpn && !isVpnActive(appContext, cfgEngineMode)) {
                    lastError = "VPN_DISCONNECTED"
                    stopSharing("error")
                    appContext.stopService(Intent(appContext, HotspotProxyService::class.java))
                    return@scheduleAtFixedRate
                }
                if (cfgAutoStopHotspot && !detectHotspot(appContext).active) {
                    lastError = "HOTSPOT_OFF"
                    stopSharing("error")
                    appContext.stopService(Intent(appContext, HotspotProxyService::class.java))
                    return@scheduleAtFixedRate
                }
            }, 2, 2, TimeUnit.SECONDS)
        }

        private fun acceptLoop(server: ServerSocket, isSocks: Boolean) {
            while (running && !server.isClosed) {
                val client = try {
                    server.accept()
                } catch (_: Exception) {
                    break
                }
                val clientIp = client.inetAddress?.hostAddress ?: ""
                if (blockedIps.contains(clientIp) || !isVpnActive(appCtx, cfgEngineMode)) {
                    runCatching { client.close() }
                    continue
                }
                activeSockets.add(client)
                workerPool.execute {
                    handleClient(client, clientIp, isSocks)
                }
            }
        }

        private fun handleClient(client: Socket, clientIp: String, isSocks: Boolean) {
            val stats = clients.computeIfAbsent(clientIp) { ClientStats(it) }
            stats.activeConns.incrementAndGet()
            stats.lastSeenMs = System.currentTimeMillis()
            var upstream: Socket? = null
            try {
                client.soTimeout = 30_000
                val cin = BufferedInputStream(client.getInputStream())
                val cout = client.getOutputStream()

                val target = if (isSocks) {
                    negotiateSocks5(cin, cout)
                } else {
                    negotiateHttpConnect(cin, cout)
                } ?: return

                if (!isVpnActive(appCtx, cfgEngineMode)) return

                upstream = Socket().apply {
                    connect(InetSocketAddress(cfgUpstreamHost, cfgUpstreamPort), 10_000)
                }
                activeSockets.add(upstream)

                // Forward target via upstream SOCKS5 proxy
                if (!openUpstreamSocks5(upstream, target.first, target.second)) {
                    if (isSocks) {
                        cout.write(byteArrayOf(0x05, 0x01, 0x00, 0x01, 0, 0, 0, 0, 0, 0))
                    } else {
                        cout.write("HTTP/1.1 502 Bad Gateway\r\n\r\n".toByteArray())
                    }
                    cout.flush()
                    return
                }

                if (isSocks) {
                    cout.write(byteArrayOf(0x05, 0x00, 0x00, 0x01, 0, 0, 0, 0, 0, 0))
                } else {
                    cout.write("HTTP/1.1 200 Connection Established\r\n\r\n".toByteArray())
                }
                cout.flush()
                client.soTimeout = 0

                val uin = upstream.getInputStream()
                val uout = upstream.getOutputStream()

                val t1 = workerPool.submit {
                    pump(cin, uout, stats, isUpload = true)
                }
                pump(uin, cout, stats, isUpload = false)
                runCatching { t1.get(2, TimeUnit.SECONDS) }
            } catch (_: Exception) {
                // Connection closed or timed out.
            } finally {
                stats.activeConns.decrementAndGet()
                activeSockets.remove(client)
                runCatching { client.close() }
                upstream?.let {
                    activeSockets.remove(it)
                    runCatching { it.close() }
                }
            }
        }

        private fun pump(input: InputStream, output: OutputStream, stats: ClientStats, isUpload: Boolean) {
            val buf = ByteArray(16 * 1024)
            while (running && isVpnActive(appCtx, cfgEngineMode)) {
                val n = input.read(buf)
                if (n <= 0) break
                output.write(buf, 0, n)
                output.flush()
                if (isUpload) {
                    stats.txBytes.addAndGet(n.toLong())
                    totalTx.addAndGet(n.toLong())
                } else {
                    stats.rxBytes.addAndGet(n.toLong())
                    totalRx.addAndGet(n.toLong())
                }
            }
        }

        private fun negotiateSocks5(cin: BufferedInputStream, cout: OutputStream): Pair<String, Int>? {
            val ver = cin.read()
            val nMethods = cin.read()
            if (ver != 0x05 || nMethods <= 0) return null
            val methods = ByteArray(nMethods)
            readFully(cin, methods)
            if (cfgAuthEnabled) {
                if (!methods.contains(0x02.toByte())) {
                    cout.write(byteArrayOf(0x05, 0xFF.toByte()))
                    cout.flush()
                    return null
                }
                cout.write(byteArrayOf(0x05, 0x02))
                cout.flush()
                val authVer = cin.read()
                val uLen = cin.read()
                if (authVer != 0x01 || uLen < 0) return null
                val uBytes = ByteArray(uLen)
                readFully(cin, uBytes)
                val pLen = cin.read()
                if (pLen < 0) return null
                val pBytes = ByteArray(pLen)
                readFully(cin, pBytes)
                val u = String(uBytes, StandardCharsets.UTF_8)
                val p = String(pBytes, StandardCharsets.UTF_8)
                if (u != cfgUsername || p != cfgPassword) {
                    cout.write(byteArrayOf(0x01, 0x01))
                    cout.flush()
                    return null
                }
                cout.write(byteArrayOf(0x01, 0x00))
                cout.flush()
            } else {
                cout.write(byteArrayOf(0x05, 0x00))
                cout.flush()
            }
            val hdr = ByteArray(4)
            readFully(cin, hdr)
            if (hdr[0] != 0x05.toByte() || hdr[1] != 0x01.toByte()) return null
            val host = when (hdr[3].toInt() and 0xFF) {
                0x01 -> {
                    val ip = ByteArray(4)
                    readFully(cin, ip)
                    InetAddress.getByAddress(ip).hostAddress ?: return null
                }
                0x03 -> {
                    val len = cin.read()
                    if (len <= 0) return null
                    val dom = ByteArray(len)
                    readFully(cin, dom)
                    String(dom, StandardCharsets.UTF_8)
                }
                0x04 -> {
                    val ip = ByteArray(16)
                    readFully(cin, ip)
                    InetAddress.getByAddress(ip).hostAddress ?: return null
                }
                else -> return null
            }
            val portBytes = ByteArray(2)
            readFully(cin, portBytes)
            val port = ((portBytes[0].toInt() and 0xFF) shl 8) or (portBytes[1].toInt() and 0xFF)
            return host to port
        }

        private fun negotiateHttpConnect(cin: BufferedInputStream, cout: OutputStream): Pair<String, Int>? {
            val lines = mutableListOf<String>()
            val sb = StringBuilder()
            while (lines.size < 64) {
                val b = cin.read()
                if (b == -1) return null
                if (b == '\n'.code) {
                    val line = sb.toString().trimEnd('\r')
                    sb.setLength(0)
                    if (line.isEmpty()) break
                    lines.add(line)
                } else {
                    sb.append(b.toChar())
                }
            }
            if (lines.isEmpty()) return null
            val req = lines[0].split(" ")
            if (req.size < 2 || !req[0].equals("CONNECT", ignoreCase = true)) {
                cout.write("HTTP/1.1 405 Method Not Allowed\r\n\r\n".toByteArray())
                cout.flush()
                return null
            }
            if (cfgAuthEnabled) {
                val authHeader = lines.firstOrNull { it.startsWith("Proxy-Authorization:", ignoreCase = true) }
                var ok = false
                if (authHeader != null) {
                    val raw = authHeader.substringAfter(":").trim()
                    if (raw.startsWith("Basic ", ignoreCase = true)) {
                        val decoded = runCatching {
                            String(Base64.decode(raw.substring(6).trim(), Base64.DEFAULT), StandardCharsets.UTF_8)
                        }.getOrDefault("")
                        ok = decoded == "$cfgUsername:$cfgPassword"
                    }
                }
                if (!ok) {
                    cout.write("HTTP/1.1 407 Proxy Authentication Required\r\nProxy-Authenticate: Basic realm=\"Evolith\"\r\n\r\n".toByteArray())
                    cout.flush()
                    return null
                }
            }
            val target = req[1]
            val idx = target.lastIndexOf(':')
            if (idx <= 0) return null
            val host = target.substring(0, idx).removePrefix("[").removeSuffix("]")
            val port = target.substring(idx + 1).toIntOrNull() ?: return null
            return host to port
        }

        private fun openUpstreamSocks5(sock: Socket, host: String, port: Int): Boolean {
            val out = sock.getOutputStream()
            val inp = sock.getInputStream()
            out.write(byteArrayOf(0x05, 0x01, 0x00))
            out.flush()
            val greet = ByteArray(2)
            readFully(inp, greet)
            if (greet[0] != 0x05.toByte() || greet[1] != 0x00.toByte()) return false

            val hostBytes = host.toByteArray(StandardCharsets.UTF_8)
            val req = ByteArray(4 + 1 + hostBytes.size + 2)
            req[0] = 0x05
            req[1] = 0x01
            req[2] = 0x00
            req[3] = 0x03
            req[4] = hostBytes.size.toByte()
            System.arraycopy(hostBytes, 0, req, 5, hostBytes.size)
            req[5 + hostBytes.size] = ((port shr 8) and 0xFF).toByte()
            req[6 + hostBytes.size] = (port and 0xFF).toByte()
            out.write(req)
            out.flush()

            val resp = ByteArray(4)
            readFully(inp, resp)
            if (resp[1] != 0x00.toByte()) return false
            when (resp[3].toInt() and 0xFF) {
                0x01 -> readFully(inp, ByteArray(6))
                0x03 -> {
                    val l = inp.read()
                    if (l > 0) readFully(inp, ByteArray(l + 2))
                }
                0x04 -> readFully(inp, ByteArray(18))
            }
            return true
        }

        private fun readFully(inp: InputStream, buf: ByteArray) {
            var off = 0
            while (off < buf.size) {
                val n = inp.read(buf, off, buf.size - off)
                if (n < 0) throw EOFException()
                off += n
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val mgr = getSystemService(NotificationManager::class.java)
            mgr.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Hotspot Sharing",
                    NotificationManager.IMPORTANCE_LOW,
                ).apply { setShowBadge(false) },
            )
        }
        startForeground(NOTIFICATION_ID, buildNotification())
    }

    private fun buildNotification(): Notification {
        val stopIntent = PendingIntent.getService(
            this,
            2,
            Intent(this, HotspotProxyService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val openIntent = PendingIntent.getActivity(
            this,
            0,
            packageManager.getLaunchIntentForPackage(packageName),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val ports = listOfNotNull(
            if (activeSocksPort > 0) "SOCKS5:$activeSocksPort" else null,
            if (activeHttpPort > 0) "HTTP:$activeHttpPort" else null,
        ).joinToString(" • ")
        return Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_logo)
            .setContentTitle("Evolith Hotspot Sharing")
            .setContentText(if (boundIp.isNotEmpty()) "$boundIp ($ports)" else "Active")
            .setContentIntent(openIntent)
            .setOngoing(true)
            .addAction(
                Notification.Action.Builder(null, "Stop", stopIntent).build(),
            )
            .build()
    }
}
