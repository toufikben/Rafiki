package com.animai.rafiq

import android.content.Context
import com.google.android.gms.nearby.Nearby
import com.google.android.gms.nearby.connection.AdvertisingOptions
import com.google.android.gms.nearby.connection.ConnectionInfo
import com.google.android.gms.nearby.connection.ConnectionLifecycleCallback
import com.google.android.gms.nearby.connection.ConnectionResolution
import com.google.android.gms.nearby.connection.DiscoveredEndpointInfo
import com.google.android.gms.nearby.connection.DiscoveryOptions
import com.google.android.gms.nearby.connection.EndpointDiscoveryCallback
import com.google.android.gms.nearby.connection.Payload
import com.google.android.gms.nearby.connection.PayloadCallback
import com.google.android.gms.nearby.connection.PayloadTransferUpdate
import com.google.android.gms.nearby.connection.Strategy
import io.flutter.plugin.common.MethodChannel

/**
 * Two phones close together find each other and their pets play together,
 * with no internet and no account (Google Nearby Connections: Bluetooth and
 * Wi-Fi directly between the phones).
 *
 * Both phones advertise and discover at once. A tap on a found pet asks to
 * connect; the other phone shows the request and its owner accepts or
 * declines; only then do the pets meet. Messages are small text payloads.
 *
 * Calls Flutter on [channel]: found(id, name), lost(id), request(id, name),
 * connected(id), disconnected(id), message(id, text), failed(text).
 */
class NearbyPlay(private val context: Context, private val channel: MethodChannel) {
    private val client = Nearby.getConnectionsClient(context)
    private val serviceId = "com.animai.rafiq.play"
    private val strategy = Strategy.P2P_POINT_TO_POINT
    private var name = "AnimAi"

    private val payloads = object : PayloadCallback() {
        override fun onPayloadReceived(endpointId: String, payload: Payload) {
            val bytes = payload.asBytes() ?: return
            channel.invokeMethod("message", mapOf("id" to endpointId, "text" to String(bytes, Charsets.UTF_8)))
        }

        override fun onPayloadTransferUpdate(endpointId: String, update: PayloadTransferUpdate) {}
    }

    private val lifecycle = object : ConnectionLifecycleCallback() {
        override fun onConnectionInitiated(endpointId: String, info: ConnectionInfo) {
            // The side that asked has already chosen; the other side decides.
            if (info.isIncomingConnection) {
                channel.invokeMethod("request", mapOf("id" to endpointId, "name" to info.endpointName))
            } else {
                client.acceptConnection(endpointId, payloads)
            }
        }

        override fun onConnectionResult(endpointId: String, resolution: ConnectionResolution) {
            if (resolution.status.isSuccess) {
                client.stopDiscovery()
                client.stopAdvertising()
                channel.invokeMethod("connected", mapOf("id" to endpointId))
            } else {
                channel.invokeMethod("failed", "connection refused")
            }
        }

        override fun onDisconnected(endpointId: String) {
            channel.invokeMethod("disconnected", mapOf("id" to endpointId))
        }
    }

    private val discovery = object : EndpointDiscoveryCallback() {
        override fun onEndpointFound(endpointId: String, info: DiscoveredEndpointInfo) {
            if (info.serviceId != serviceId) return
            channel.invokeMethod("found", mapOf("id" to endpointId, "name" to info.endpointName))
        }

        override fun onEndpointLost(endpointId: String) {
            channel.invokeMethod("lost", mapOf("id" to endpointId))
        }
    }

    fun start(petName: String) {
        name = petName
        client.startAdvertising(name, serviceId, lifecycle,
            AdvertisingOptions.Builder().setStrategy(strategy).build())
            .addOnFailureListener { channel.invokeMethod("failed", "advertise: ${it.message}") }
        client.startDiscovery(serviceId, discovery,
            DiscoveryOptions.Builder().setStrategy(strategy).build())
            .addOnFailureListener { channel.invokeMethod("failed", "discover: ${it.message}") }
    }

    fun connect(endpointId: String) {
        client.requestConnection(name, endpointId, lifecycle)
            .addOnFailureListener { channel.invokeMethod("failed", "connect: ${it.message}") }
    }

    fun accept(endpointId: String) {
        client.acceptConnection(endpointId, payloads)
    }

    fun reject(endpointId: String) {
        client.rejectConnection(endpointId)
    }

    fun send(endpointId: String, text: String) {
        client.sendPayload(endpointId, Payload.fromBytes(text.toByteArray(Charsets.UTF_8)))
    }

    fun stop() {
        client.stopAdvertising()
        client.stopDiscovery()
        client.stopAllEndpoints()
    }
}
