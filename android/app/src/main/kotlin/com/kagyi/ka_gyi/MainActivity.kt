package com.kagyi.ka_gyi

import android.content.Intent
import android.graphics.*
import android.graphics.pdf.PdfDocument
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var certificate: Triple<String,String,MethodChannel.Result>? = null

    @Deprecated("Activity file picker callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != 1406) {
            super.onActivityResult(requestCode,resultCode,data)
            return
        }
        val (name,date,reply) = certificate ?: return
        certificate = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) { reply.success(false); return }
        try {
            val doc = PdfDocument()
            try {
                val page = doc.startPage(PdfDocument.PageInfo.Builder(842,595,1).create())
                val canvas = page.canvas
                canvas.drawColor(Color.rgb(255,250,237))
                val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    textAlign = Paint.Align.CENTER
                    typeface = Typeface.DEFAULT_BOLD
                    style = Paint.Style.STROKE
                    strokeWidth = 4f
                    color = Color.rgb(26,105,95)
                }
                canvas.drawRoundRect(26f,26f,816f,569f,22f,22f,paint)
                paint.color = Color.rgb(230,170,66)
                canvas.drawRoundRect(36f,36f,806f,559f,16f,16f,paint)
                paint.style = Paint.Style.FILL
                fun line(text:String,y:Float,size:Float,color:String) {
                    paint.color=Color.parseColor(color)
                    paint.textSize=size
                    if (paint.measureText(text)>700f) paint.textSize *= 700f/paint.measureText(text)
                    canvas.drawText(text,421f,y,paint)
                }
                line("KA GYI    •    ကကြီး",108f,22f,"#20786A")
                line("Certificate of Achievement",182f,42f,"#264653")
                line("★   ★   ★",235f,30f,"#CA8620")
                line(name,311f,46f,"#20786A")
                line("မြန်မာဗျည်း ၃၃ လုံးကို လေ့ကျင့်ပြီးမြောက်ခဲ့ပါသည်။",386f,24f,"#264653")
                line("Completed all 33 Myanmar consonants",430f,23f,"#264653")
                line("Issued   "+date,507f,17f,"#20786A")
                doc.finishPage(page)
                requireNotNull(contentResolver.openOutputStream(uri)).use { doc.writeTo(it) }
            } finally { doc.close() }
            reply.success(true)
        } catch (_: Exception) { reply.error("pdf",null,null) }
    }

    private var store: Store? = null
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val vault = Vault(this)
        MethodChannel(engine.dartExecutor.binaryMessenger, "kagyi/store").setMethodCallHandler { call, reply ->
            fun str(key: String) = call.argument<String>(key).orEmpty()
            try {
                when (call.method) {
                    "certificate" -> {
                        if (certificate != null) { reply.error("busy",null,null); return@setMethodCallHandler }
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type="application/pdf"
                            putExtra(Intent.EXTRA_TITLE,"KaGyi-Certificate.pdf")
                        }
                        startActivityForResult(intent,1406)
                        certificate=Triple(str("name"),str("date"),reply)
                    }
                    "get" -> reply.success(vault.read(str("id")))
                    "put" -> reply.success(vault.put(str("id"), str("value")).let { true })
                    "check" -> reply.success(vault.verify(str("value"), str("key"), str("id"), str("installation")))
                    "preview" -> reply.success(packageName.endsWith(".stabilitypreview"))
                    "devicePreview" -> reply.success(packageName.endsWith(".devicepreview"))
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
