package com.kagyi.ka_gyi

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var store: Store? = null
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val vault = Vault(this)
        MethodChannel(engine.dartExecutor.binaryMessenger, "kagyi/store").setMethodCallHandler { call, reply ->
            fun str(key: String) = call.argument<String>(key).orEmpty()
            try {
                when (call.method) {
                    "get" -> reply.success(vault.read(str("id")))
                    "put" -> reply.success(vault.put(str("id"), str("value")).let { true })
                    "check" -> reply.success(vault.verify(str("value"), str("key"), str("id"), str("installation")))
                    "preview" -> reply.success(packageName.endsWith(".premiumpreview"))
                    "price", "buy", "restore" -> {
                        val billing = store ?: Store(this).also { store = it }
                        billing.run(call.method, reply)
                    }
                    else -> reply.notImplemented()
                }
            } catch (_: Exception) { reply.error("unavailable", null, null) }
        }
    }
    override fun onDestroy() {
        store?.close()
        super.onDestroy()
    }
}
