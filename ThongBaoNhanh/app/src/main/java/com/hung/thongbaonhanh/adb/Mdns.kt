package com.hung.thongbaonhanh.adb

import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.net.wifi.WifiManager
import android.os.Build
import com.hung.thongbaonhanh.core.LogBook
import java.net.Inet4Address
import java.net.NetworkInterface
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * Tim cong go loi khong day cua chinh may bang NsdManager.
 * (Bo tim AdbMdns cua libadb-android khong bao ket qua tren Android 17 / OriginOS 7.)
 * Chi nhan dich vu co dia chi thuoc chinh may.
 */
class Mdns(private val ctx: Context, private val type: String, private val onFound: (port: Int) -> Unit) {
    private val nsd = ctx.getSystemService(NsdManager::class.java)
    private val exec = Executors.newSingleThreadExecutor()
    private var lock: WifiManager.MulticastLock? = null
    @Volatile private var running = false

    private val listener = object : NsdManager.DiscoveryListener {
        override fun onDiscoveryStarted(serviceType: String) { LogBook.log("mdns_started", "type" to type) }
        override fun onDiscoveryStopped(serviceType: String) {}
        override fun onStartDiscoveryFailed(serviceType: String, errorCode: Int) {
            LogBook.log("mdns_start_failed", "type" to type, "code" to errorCode)
        }
        override fun onStopDiscoveryFailed(serviceType: String, errorCode: Int) {}
        override fun onServiceFound(info: NsdServiceInfo) {
            LogBook.log("mdns_found", "type" to type, "name" to info.serviceName.take(40))
            resolve(info)
        }
        override fun onServiceLost(info: NsdServiceInfo) { LogBook.log("mdns_lost", "type" to type) }
    }

    private fun localAddrs(): Set<String> = runCatching {
        NetworkInterface.getNetworkInterfaces().toList().flatMap { it.inetAddresses.toList() }
            .filterIsInstance<Inet4Address>().map { it.hostAddress ?: "" }.toSet()
    }.getOrDefault(emptySet())

    private fun accept(hosts: List<String>, port: Int) {
        val mine = localAddrs()
        val ok = port > 0 && (hosts.isEmpty() || hosts.any { it in mine })
        LogBook.log("mdns_resolved", "type" to type, "port" to port, "mine" to ok)
        if (ok) onFound(port)
    }

    @Suppress("DEPRECATION")
    private fun resolve(info: NsdServiceInfo) {
        if (Build.VERSION.SDK_INT >= 34) {
            nsd.registerServiceInfoCallback(info, exec, object : NsdManager.ServiceInfoCallback {
                override fun onServiceInfoCallbackRegistrationFailed(errorCode: Int) {
                    LogBook.log("mdns_resolve_failed", "type" to type, "code" to errorCode)
                }
                override fun onServiceUpdated(si: NsdServiceInfo) {
                    accept(si.hostAddresses.mapNotNull { it.hostAddress }, si.port)
                    runCatching { nsd.unregisterServiceInfoCallback(this) }
                }
                override fun onServiceLost() {}
                override fun onServiceInfoCallbackUnregistered() {}
            })
        } else {
            nsd.resolveService(info, object : NsdManager.ResolveListener {
                override fun onResolveFailed(si: NsdServiceInfo, errorCode: Int) {
                    LogBook.log("mdns_resolve_failed", "type" to type, "code" to errorCode)
                }
                override fun onServiceResolved(si: NsdServiceInfo) {
                    accept(listOfNotNull(si.host?.hostAddress), si.port)
                }
            })
        }
    }

    fun start() {
        if (running) return
        running = true
        runCatching {
            lock = ctx.getSystemService(WifiManager::class.java).createMulticastLock("tbn_mdns").apply { setReferenceCounted(false); acquire() }
        }
        try {
            nsd.discoverServices(type, NsdManager.PROTOCOL_DNS_SD, listener)
        } catch (e: Exception) {
            LogBook.log("mdns_start_failed", "type" to type, "err" to e.javaClass.simpleName)
        }
    }

    fun stop() {
        if (!running) return
        running = false
        runCatching { nsd.stopServiceDiscovery(listener) }
        runCatching { lock?.release() }
    }

    companion object {
        const val PAIRING = "_adb-tls-pairing._tcp"
        const val CONNECT = "_adb-tls-connect._tcp"

        /** Tim cong mot lan, cho toi da timeoutMs. */
        fun findPort(ctx: Context, type: String, timeoutMs: Long): Int? {
            var port: Int? = null
            val latch = CountDownLatch(1)
            val m = Mdns(ctx, type) { p -> port = p; latch.countDown() }
            m.start()
            latch.await(timeoutMs, TimeUnit.MILLISECONDS)
            m.stop()
            return port
        }
    }
}
