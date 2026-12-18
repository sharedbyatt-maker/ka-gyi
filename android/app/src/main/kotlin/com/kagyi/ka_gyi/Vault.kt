package com.kagyi.ka_gyi

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties.*
import android.util.Base64
import java.security.*
import java.security.spec.X509EncodedKeySpec
import javax.crypto.*
import javax.crypto.spec.GCMParameterSpec
import org.json.JSONObject

internal class Vault(context: Context) {
    private val prefs = context.getSharedPreferences("ka_private", Context.MODE_PRIVATE)
    private val key: SecretKey by lazy {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey("kagyi", null) as? SecretKey) ?: KeyGenerator
            .getInstance(KEY_ALGORITHM_AES, "AndroidKeyStore").run {
                init(KeyGenParameterSpec.Builder("kagyi", PURPOSE_ENCRYPT or PURPOSE_DECRYPT)
                    .setBlockModes(BLOCK_MODE_GCM).setEncryptionPaddings(ENCRYPTION_PADDING_NONE).build())
                generateKey()
            }
    }
    fun put(id: String, value: String) {
        if (value.isEmpty()) { prefs.edit().remove(id).apply(); return }
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key)
        cipher.updateAAD(id.toByteArray())
        val bytes = cipher.iv + cipher.doFinal(value.toByteArray())
        prefs.edit().putString(id, Base64.encodeToString(bytes, Base64.NO_WRAP)).apply()
    }
    fun read(id: String): String {
        val stored = prefs.getString(id, null) ?: return ""
        val bytes = Base64.decode(stored, Base64.DEFAULT)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, bytes, 0, 12))
        cipher.updateAAD(id.toByteArray())
        return String(cipher.doFinal(bytes.copyOfRange(12,bytes.size)))
    }
    fun verify(receipt: String, publicKey: String, source: String, installation: String): Boolean {
        val parts = receipt.split('.')
        if (parts.size != 2) return false
        val keySpec = X509EncodedKeySpec(Base64.decode(publicKey, Base64.DEFAULT))
        val verifier = Signature.getInstance("SHA256withRSA")
        verifier.initVerify(KeyFactory.getInstance("RSA").generatePublic(keySpec))
        verifier.update(parts[0].toByteArray())
        if (!verifier.verify(Base64.decode(parts[1], Base64.URL_SAFE))) return false
        val data = JSONObject(String(Base64.decode(parts[0], Base64.URL_SAFE)))
        return data.getString("product") == PRODUCT && data.getString("source") == source &&
            data.getString("installation") == installation
    }
}
