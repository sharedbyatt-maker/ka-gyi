package com.kagyi.ka_gyi

import android.app.Activity
import com.android.billingclient.api.*
import io.flutter.plugin.common.MethodChannel.Result

internal const val PRODUCT = "ka_gyi_lifetime_unlock"

internal class Store(private val activity: Activity) {
    private var checkout: Result? = null
    private var connecting = false
    private val client = BillingClient.newBuilder(activity)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .enableAutoServiceReconnection()
        .setListener { status, purchases ->
            val reply = checkout
            checkout = null
            if (reply != null) deliver(reply, status, purchases.orEmpty())
        }.build()

    private fun deliver(reply: Result, status: BillingResult, purchases: List<Purchase>) {
        val item = purchases.firstOrNull { PRODUCT in it.products }
        when {
            status.responseCode == BillingClient.BillingResponseCode.USER_CANCELED -> reply.error("cancel", null, null)
            status.responseCode != 0 -> reply.error("store", null, null)
            item == null -> reply.success("")
            item.purchaseState == Purchase.PurchaseState.PURCHASED -> reply.success(item.purchaseToken)
            else -> reply.error("pending", null, null)
        }
    }

    fun run(action: String, reply: Result) {
        if (checkout != null || connecting) return reply.error("busy", null, null)
        if (client.isReady) return execute(action, reply)
        connecting = true
        client.startConnection(object : BillingClientStateListener {
            override fun onBillingServiceDisconnected() {}
            override fun onBillingSetupFinished(status: BillingResult) {
                connecting = false
                if (status.responseCode == 0) execute(action, reply)
                else reply.error("store", null, null)
            }
        })
    }

    private fun execute(action: String, reply: Result) {
        val type = BillingClient.ProductType.INAPP
        if (action == "restore") {
            client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(type).build()) {
                status, list -> deliver(reply, status, list)
            }
            return
        }
        val product = QueryProductDetailsParams.Product.newBuilder()
            .setProductId(PRODUCT).setProductType(type).build()
        client.queryProductDetailsAsync(
            QueryProductDetailsParams.newBuilder().setProductList(listOf(product)).build()
        ) { status, found ->
            val details = found.productDetailsList.firstOrNull()
            val offer = details?.oneTimePurchaseOfferDetails
            if (status.responseCode != 0 || details == null || offer == null) {
                reply.error("store", null, null)
            } else if (action == "price") {
                reply.success(offer.formattedPrice)
            } else activity.runOnUiThread {
                val builder = BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(details)
                offer.offerToken?.let { if (it.isNotEmpty()) builder.setOfferToken(it) }
                checkout = reply
                val result = client.launchBillingFlow(activity, BillingFlowParams.newBuilder()
                    .setProductDetailsParamsList(listOf(builder.build())).build())
                if (result.responseCode != 0 && checkout != null) {
                    checkout = null
                    reply.error("store", null, null)
                }
            }
        }
    }
    fun close() = client.endConnection()
}
