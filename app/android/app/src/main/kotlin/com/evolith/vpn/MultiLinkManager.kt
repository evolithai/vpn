package com.evolith.vpn

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.TelephonyNetworkSpecifier
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.telephony.SubscriptionInfo
import android.telephony.SubscriptionManager
import android.telephony.TelephonyManager
import android.util.Log
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.ConcurrentHashMap

/**
 * Discovers and keeps alive multiple physical Android networks (Wi-Fi,
 * Cellular SIM 1 / SIM 2, Ethernet, USB) via ConnectivityManager, inspects
 * device Multi-SIM (DSDS/DSDA) hardware/OS support via SubscriptionManager &
 * TelephonyManager, and binds Go core sockets to specific networks using
 * Network.bindSocket.
 */
object MultiLinkManager : mobile.SocketBinder {
    private const val TAG = "MultiLinkManager"

    private val networks = ConcurrentHashMap<String, Network>()
    private val linkMeta = ConcurrentHashMap<String, JSONObject>()
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile private var started = false
    @Volatile private var multiLinkActive = false
    @Volatile private var dualSimEnabled = true
    @Volatile private var cm: ConnectivityManager? = null
    @Volatile private var appCtx: Context? = null
    private var monitorCallback: ConnectivityManager.NetworkCallback? = null
    private val activeRequests = mutableListOf<ConnectivityManager.NetworkCallback>()
    private val unavailableTransports = ConcurrentHashMap.newKeySet<String>()

    @Synchronized
    fun ensureStarted(context: Context) {
        val ctx = context.applicationContext
        appCtx = ctx
        if (started) return
        val connMgr = ctx.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        cm = connMgr
        mobile.Mobile.setNetworkBinder(this)

        val req = NetworkRequest.Builder()
            .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .addCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
            .build()

        val cb = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                inspectAndPublish(connMgr, network)
            }

            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
                inspectAndPublish(connMgr, network, caps)
            }

            override fun onLost(network: Network) {
                val id = network.networkHandle.toString()
                networks.remove(id)
                linkMeta.remove(id)
                publishToCore()
            }
        }
        monitorCallback = cb
        runCatching { connMgr.registerNetworkCallback(req, cb) }
            .onFailure { Log.w(TAG, "registerNetworkCallback failed", it) }

        // Seed currently known networks right away.
        runCatching {
            @Suppress("DEPRECATION")
            for (net in connMgr.allNetworks) {
                inspectAndPublish(connMgr, net)
            }
        }
        started = true
    }

    @Synchronized
    fun setMultiLinkActive(context: Context, active: Boolean, dualSim: Boolean = true) {
        ensureStarted(context)
        val connMgr = cm ?: return
        multiLinkActive = active
        dualSimEnabled = dualSim

        // Always clear previous active requests before re-registering so
        // toggling or refreshing networks never leaks or misses callbacks.
        for (cb in activeRequests) {
            runCatching { connMgr.unregisterNetworkCallback(cb) }
        }
        activeRequests.clear()
        unavailableTransports.clear()

        if (!active) {
            CoreService.refreshUnderlyingNetworks()
            return
        }

        // 1. Request Wi-Fi persistently (net-merge pattern).
        requestTransport(connMgr, "wifi") {
            NetworkRequest.Builder()
                .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
                .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                .build()
        }?.let { activeRequests.add(it) }

        // 2. Request Ethernet persistently if present.
        requestTransport(connMgr, "ethernet") {
            NetworkRequest.Builder()
                .addTransportType(NetworkCapabilities.TRANSPORT_ETHERNET)
                .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                .build()
        }?.let { activeRequests.add(it) }

        // 3. Request Cellular persistently so Android keeps Mobile Data active
        // alongside Wi-Fi (matching net-merge's ConnectivityManager.requestNetwork).
        val sims = readActiveSims(context)
        if (dualSim && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && sims.size >= 2) {
            for (sim in sims) {
                val subId = sim.subscriptionId
                val key = "sim_${sim.simSlotIndex + 1}"
                requestTransport(connMgr, key) {
                    NetworkRequest.Builder()
                        .addTransportType(NetworkCapabilities.TRANSPORT_CELLULAR)
                        .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                        .setNetworkSpecifier(
                            TelephonyNetworkSpecifier.Builder()
                                .setSubscriptionId(subId)
                                .build(),
                        )
                        .build()
                }?.let { activeRequests.add(it) }
            }
        }
        // Always also keep a generic persistent cellular request (like net-merge)
        // so the primary data SIM stays active alongside Wi-Fi even without
        // READ_PHONE_STATE or on DSDS devices.
        requestTransport(connMgr, "cellular") {
            NetworkRequest.Builder()
                .addTransportType(NetworkCapabilities.TRANSPORT_CELLULAR)
                .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                .build()
        }?.let { activeRequests.add(it) }

        CoreService.refreshUnderlyingNetworks()
    }

    fun getActiveNetworksArray(): Array<Network>? {
        if (!multiLinkActive) return null
        val arr = networks.values.toTypedArray()
        return if (arr.isEmpty()) null else arr
    }

    private fun requestTransport(
        connMgr: ConnectivityManager,
        label: String,
        buildReq: () -> NetworkRequest,
    ): ConnectivityManager.NetworkCallback? {
        val req = buildReq()
        val cb = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                unavailableTransports.remove(label)
                inspectAndPublish(connMgr, network)
            }

            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
                inspectAndPublish(connMgr, network, caps)
            }

            override fun onUnavailable() {
                unavailableTransports.add(label)
                Log.i(TAG, "requestNetwork($label) unavailable on this device/state")
            }

            override fun onLost(network: Network) {
                val id = network.networkHandle.toString()
                networks.remove(id)
                linkMeta.remove(id)
                publishToCore()
            }
        }
        return runCatching {
            connMgr.requestNetwork(req, cb)
            cb
        }.onFailure {
            unavailableTransports.add(label)
            Log.w(TAG, "requestNetwork($label) failed", it)
        }.getOrNull()
    }

    private fun inspectAndPublish(
        connMgr: ConnectivityManager,
        network: Network,
        knownCaps: NetworkCapabilities? = null,
    ) {
        val caps = knownCaps ?: connMgr.getNetworkCapabilities(network) ?: return
        if (caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) return
        if (!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) return

        val id = network.networkHandle.toString()
        val ctx = appCtx
        val (type, name, subId, slotIdx) = resolveNetworkLabel(ctx, caps)
        val validated = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
        val downKbps = caps.linkDownstreamBandwidthKbps
        val upKbps = caps.linkUpstreamBandwidthKbps

        networks[id] = network
        linkMeta[id] = JSONObject().apply {
            put("id", id)
            put("name", name)
            put("type", type)
            put("sub_id", subId)
            put("slot_index", slotIdx)
            put("validated", validated)
            put("down_kbps", downKbps)
            put("up_kbps", upKbps)
            put("connected", true)
            put("has_internet", validated || caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET))
        }
        publishToCore()
    }

    private data class LabelInfo(
        val type: String,
        val name: String,
        val subId: Int,
        val slotIndex: Int,
    )

    private fun resolveNetworkLabel(ctx: Context?, caps: NetworkCapabilities): LabelInfo {
        if (caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)) {
            return LabelInfo("ethernet", "Ethernet", -1, -1)
        }
        if (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) {
            return LabelInfo("wifi", "Wi-Fi", -1, -1)
        }
        if (caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)) {
            var subId = -1
            var slotIdx = -1
            var carrier = ""
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val spec = caps.networkSpecifier
                if (spec is TelephonyNetworkSpecifier) {
                    subId = spec.subscriptionId
                }
            }
            if (ctx != null) {
                val sims = readActiveSims(ctx)
                val matched = if (subId != -1) {
                    sims.firstOrNull { it.subscriptionId == subId }
                } else {
                    val defSub = SubscriptionManager.getDefaultDataSubscriptionId()
                    sims.firstOrNull { it.subscriptionId == defSub } ?: sims.firstOrNull()
                }
                if (matched != null) {
                    subId = matched.subscriptionId
                    slotIdx = matched.simSlotIndex
                    carrier = matched.carrierName?.toString()?.trim().orEmpty()
                }
            }
            val simTag = if (slotIdx >= 0) "SIM ${slotIdx + 1}" else "Mobile Data"
            val fullName = if (carrier.isNotEmpty() && slotIdx >= 0) "$simTag • $carrier" else simTag
            return LabelInfo("cellular", fullName, subId, slotIdx)
        }
        return LabelInfo("other", "Network", -1, -1)
    }

    private fun readActiveSims(context: Context): List<SubscriptionInfo> {
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.READ_PHONE_STATE) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return emptyList()
        }
        return runCatching {
            val sm = context.getSystemService(Context.TELEPHONY_SUBSCRIPTION_SERVICE) as SubscriptionManager
            sm.activeSubscriptionInfoList ?: emptyList()
        }.getOrDefault(emptyList())
    }

    fun getCapabilitySnapshot(context: Context): Map<String, Any?> {
        ensureStarted(context)
        val hasPerm = ContextCompat.checkSelfPermission(context, Manifest.permission.READ_PHONE_STATE) ==
            PackageManager.PERMISSION_GRANTED
        val tm = context.getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager
        val modemCount = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            runCatching { tm.activeModemCount }.getOrDefault(1)
        } else {
            @Suppress("DEPRECATION")
            runCatching { tm.phoneCount }.getOrDefault(1)
        }
        val multiSimSupportedCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            runCatching { tm.isMultiSimSupported }.getOrDefault(-1)
        } else {
            -1
        }
        val sims = readActiveSims(context)
        val defaultDataSubId = SubscriptionManager.getDefaultDataSubscriptionId()
        val cellularLinksCount = linkMeta.values.count { it.optString("type") == "cellular" }

        val deviceMode = when {
            modemCount <= 1 || sims.size <= 1 -> "SINGLE_SIM"
            cellularLinksCount >= 2 -> "DUAL_SIM_DSDA"
            else -> "DUAL_SIM_DSDS"
        }

        val simList = sims.map { info ->
            mapOf(
                "sub_id" to info.subscriptionId,
                "slot" to (info.simSlotIndex + 1),
                "carrier" to (info.carrierName?.toString() ?: ""),
                "is_default_data" to (info.subscriptionId == defaultDataSubId),
            )
        }

        return mapOf(
            "device_mode" to deviceMode,
            "modem_count" to modemCount,
            "sim_count" to sims.size,
            "multi_sim_supported_code" to multiSimSupportedCode,
            "has_phone_permission" to hasPerm,
            "default_data_sub_id" to defaultDataSubId,
            "concurrent_cellular_active" to cellularLinksCount,
            "unavailable_transports" to unavailableTransports.toList(),
            "sims" to simList,
        )
    }

    private fun publishToCore() {
        val arr = JSONArray()
        for (obj in linkMeta.values) {
            arr.put(obj)
        }
        mobile.Mobile.updatePhysicalNetworks(arr.toString())
        CoreService.refreshUnderlyingNetworks()
    }

    override fun bindSocket(fd: Int, netID: String): Boolean {
        val net = networks[netID] ?: return false
        return runCatching {
            ParcelFileDescriptor.fromFd(fd).use { pfd ->
                net.bindSocket(pfd.fileDescriptor)
            }
            true
        }.onFailure {
            Log.w(TAG, "bindSocket failed netID=$netID fd=$fd", it)
        }.getOrDefault(false)
    }
}
