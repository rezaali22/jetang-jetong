package com.rahcreatives.jj.support

import android.util.Log
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingClientStateListener
import com.android.billingclient.api.BillingFlowParams
import com.android.billingclient.api.BillingResult
import com.android.billingclient.api.ConsumeParams
import com.android.billingclient.api.PendingPurchasesParams
import com.android.billingclient.api.ProductDetails
import com.android.billingclient.api.Purchase
import com.android.billingclient.api.PurchasesUpdatedListener
import com.android.billingclient.api.QueryProductDetailsParams
import com.android.billingclient.api.QueryPurchasesParams
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import org.json.JSONArray
import org.json.JSONObject

/**
 * Google Play Billing for the Donasi page: one-time, consumable products
 * (one per amount), bought and consumed at once, so the same amount can be
 * given again. A donation changes nothing in the game.
 *
 * GDScript side (res://src/support/play_billing.gd):
 *   var b = Engine.get_singleton("JJBilling")
 *   b.startConnection()                      -> connected / connect_failed(code, detail)
 *   b.queryProducts("donasi_10000,donasi_20000") -> products_loaded(json) / products_failed(code, detail)
 *   b.purchase("donasi_20000")               -> purchase_succeeded(product_id, order_id, token)
 *                                              / purchase_pending(product_id)
 *                                              / purchase_failed(code, detail)
 *
 * products_loaded's JSON: [{"id", "price", "title"}], price as Google Play
 * formats it for the player ("Rp 20.000").
 *
 * Failure codes: "cancelled" (player closed the sheet), "offline",
 * "unavailable" (no Google Play / billing on this phone), "not_set_up" (the
 * product is missing in Play Console, or the build is not from a Play
 * testing track), "failed". Details go to logcat tag JJBilling.
 */
class JJBilling(godot: Godot) : GodotPlugin(godot), PurchasesUpdatedListener {

    private var client: BillingClient? = null
    private val details = mutableMapOf<String, ProductDetails>()

    override fun getPluginName(): String = "JJBilling"

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo("connected"),
        SignalInfo("connect_failed", String::class.java, String::class.java),
        SignalInfo("products_loaded", String::class.java),
        SignalInfo("products_failed", String::class.java, String::class.java),
        SignalInfo("purchase_succeeded", String::class.java, String::class.java, String::class.java),
        SignalInfo("purchase_pending", String::class.java),
        SignalInfo("purchase_failed", String::class.java, String::class.java),
    )

    /** Connects to Google Play; also finishes purchases left unconsumed. */
    @UsedByGodot
    fun startConnection() {
        val act = activity
        if (act == null) {
            emit("connect_failed", "failed", "no activity")
            return
        }
        val c = client ?: BillingClient.newBuilder(act)
            .setListener(this)
            .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
            .build()
            .also { client = it }
        if (c.isReady) {
            emit("connected")
            return
        }
        c.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(result: BillingResult) {
                if (result.responseCode == BillingClient.BillingResponseCode.OK) {
                    emit("connected")
                    finishLeftovers()
                } else {
                    val code = codeFor(result.responseCode)
                    Log.w(TAG, "connect failed [$code] ${result.debugMessage}")
                    emit("connect_failed", code, result.debugMessage)
                }
            }

            override fun onBillingServiceDisconnected() {
                Log.i(TAG, "billing service disconnected")
            }
        })
    }

    /** Loads prices for [idsCsv] (comma-separated product ids). */
    @UsedByGodot
    fun queryProducts(idsCsv: String) {
        val c = client
        if (c == null || !c.isReady) {
            emit("products_failed", "failed", "not connected")
            return
        }
        val list = idsCsv.split(",").map { it.trim() }.filter { it.isNotEmpty() }.map {
            QueryProductDetailsParams.Product.newBuilder()
                .setProductId(it)
                .setProductType(BillingClient.ProductType.INAPP)
                .build()
        }
        if (list.isEmpty()) {
            emit("products_loaded", "[]")
            return
        }
        val params = QueryProductDetailsParams.newBuilder().setProductList(list).build()
        c.queryProductDetailsAsync(params) { result, found ->
            if (result.responseCode != BillingClient.BillingResponseCode.OK) {
                val code = codeFor(result.responseCode)
                Log.w(TAG, "query failed [$code] ${result.debugMessage}")
                emit("products_failed", code, result.debugMessage)
                return@queryProductDetailsAsync
            }
            val out = JSONArray()
            for (d in found.productDetailsList) {
                details[d.productId] = d
                out.put(JSONObject()
                    .put("id", d.productId)
                    .put("price", d.oneTimePurchaseOfferDetails?.formattedPrice ?: "")
                    .put("title", d.name))
            }
            emit("products_loaded", out.toString())
        }
    }

    /** Opens Google Play's payment sheet for [productId] (queried before). */
    @UsedByGodot
    fun purchase(productId: String) {
        val c = client
        val act = activity
        val d = details[productId]
        if (c == null || !c.isReady || act == null) {
            emit("purchase_failed", "failed", "not connected")
            return
        }
        if (d == null) {
            emit("purchase_failed", "not_set_up", "unknown product $productId")
            return
        }
        val product = BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(d).build()
        val params = BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(product)).build()
        act.runOnUiThread {
            val result = c.launchBillingFlow(act, params)
            if (result.responseCode != BillingClient.BillingResponseCode.OK) {
                val code = codeFor(result.responseCode)
                Log.w(TAG, "launch failed [$code] ${result.debugMessage}")
                emit("purchase_failed", code, result.debugMessage)
            }
        }
    }

    override fun onPurchasesUpdated(result: BillingResult, purchases: MutableList<Purchase>?) {
        when (result.responseCode) {
            BillingClient.BillingResponseCode.OK -> purchases?.forEach { handle(it) }
            BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED -> finishLeftovers()
            else -> {
                val code = codeFor(result.responseCode)
                Log.w(TAG, "purchase failed [$code] ${result.debugMessage}")
                emit("purchase_failed", code, result.debugMessage)
            }
        }
    }

    /** Consumes a paid purchase (so the amount can be given again) and reports it. */
    private fun handle(purchase: Purchase) {
        val productId = purchase.products.firstOrNull() ?: ""
        when (purchase.purchaseState) {
            Purchase.PurchaseState.PURCHASED -> {
                val params = ConsumeParams.newBuilder().setPurchaseToken(purchase.purchaseToken).build()
                client?.consumeAsync(params) { r, _ ->
                    if (r.responseCode == BillingClient.BillingResponseCode.OK) {
                        emit("purchase_succeeded", productId, purchase.orderId ?: "", purchase.purchaseToken)
                    } else {
                        Log.w(TAG, "consume failed ${r.responseCode} ${r.debugMessage}")
                        emit("purchase_failed", codeFor(r.responseCode), r.debugMessage)
                    }
                }
            }
            Purchase.PurchaseState.PENDING -> emit("purchase_pending", productId)
            else -> Unit
        }
    }

    /** Purchases paid but not consumed (the game closed mid-way). */
    private fun finishLeftovers() {
        val params = QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build()
        client?.queryPurchasesAsync(params) { r, list ->
            if (r.responseCode == BillingClient.BillingResponseCode.OK) {
                list.filter { it.purchaseState == Purchase.PurchaseState.PURCHASED }.forEach { handle(it) }
            }
        }
    }

    override fun onMainDestroy() {
        client?.endConnection()
        client = null
        super.onMainDestroy()
    }

    private fun codeFor(response: Int): String = when (response) {
        BillingClient.BillingResponseCode.USER_CANCELED -> "cancelled"
        BillingClient.BillingResponseCode.SERVICE_UNAVAILABLE,
        BillingClient.BillingResponseCode.SERVICE_DISCONNECTED,
        BillingClient.BillingResponseCode.NETWORK_ERROR -> "offline"
        BillingClient.BillingResponseCode.BILLING_UNAVAILABLE,
        BillingClient.BillingResponseCode.FEATURE_NOT_SUPPORTED -> "unavailable"
        BillingClient.BillingResponseCode.ITEM_UNAVAILABLE,
        BillingClient.BillingResponseCode.DEVELOPER_ERROR -> "not_set_up"
        else -> "failed"
    }

    private fun emit(signal: String, vararg args: Any) {
        // Hand the result to Godot on its own thread.
        runOnRenderThread { emitSignal(signal, *args) }
    }

    private companion object {
        const val TAG = "JJBilling"
    }
}
