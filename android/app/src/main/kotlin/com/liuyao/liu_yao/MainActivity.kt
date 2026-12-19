package com.liuyao.liu_yao

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    private val alias = "liuyao-reading-config"
    private val preferences by lazy { getSharedPreferences("liuyao-local", MODE_PRIVATE) }
    private lateinit var deskImages: DeskImages
    private var pendingPick: MethodChannel.Result? = null

    private companion object {
        const val PICK_DESK_IMAGE = 0x4D17
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        deskImages = DeskImages(applicationContext, preferences)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "liuyao/local")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "pickDeskImage" -> pickDeskImage(result)
                        "loadDeskImage", "saveDeskImage", "resetDeskImage", "deleteDeskDraft",
                        "loadDeskStyle", "saveDeskStyle" -> deskImages.handle(call, result)
                        "openModelRegistration" -> {
                            val source = Uri.parse(call.arguments as String)
                            if (source.scheme != "https" || source.authority != "maas.antdigital.com" ||
                                source.query != null || source.fragment != null ||
                                !(source.encodedPath ?: "").matches(Regex("/(invite/[A-Za-z0-9_-]+)?"))) {
                                result.error("registration_url", "注册链接无效", null)
                            } else {
                                try {
                                    startActivity(Intent(Intent.ACTION_VIEW, source))
                                    result.success(null)
                                } catch (_: ActivityNotFoundException) {
                                    result.error("registration_browser", "未找到浏览器", null)
                                }
                            }
                        }
                        "openClassicSource" -> {
                            val source = Uri.parse(call.arguments as String)
                            if (source.scheme != "https" || source.authority != "zh.wikisource.org") {
                                result.error("source_url", "底本地址无效", null)
                            } else {
                                try {
                                    startActivity(Intent(Intent.ACTION_VIEW, source))
                                    result.success(null)
                                } catch (_: ActivityNotFoundException) {
                                    result.error("source_browser", "未找到可打开底本的浏览器", null)
                                }
                            }
                        }
                        "loadMuted" -> result.success(preferences.getBoolean("muted", false))
                        "saveMuted" -> {
                            check(preferences.edit().putBoolean("muted", call.arguments as Boolean).commit())
                            result.success(null)
                        }
                        "loadConfig" -> result.success(preferences.getString("config", null)?.let(::decrypt))
                        "saveConfig" -> {
                            val value = call.arguments as String?
                            val editor = preferences.edit()
                            if (value == null) editor.remove("config")
                            else editor.putString("config", encrypt(value))
                            check(editor.commit())
                            result.success(null)
                        }
                        "loadSession" -> result.success(preferences.getString("session", null))
                        "saveSession" -> {
                            val value = call.arguments as String?
                            val editor = preferences.edit()
                            if (value == null) editor.remove("session") else editor.putString("session", value)
                            check(editor.commit())
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("local_storage", "不能读取或保存本机数据", null)
                }
            }
    }

    private fun pickDeskImage(result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("desk_busy", "正在选择案景图片", null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
            putExtra(Intent.EXTRA_LOCAL_ONLY, true)
        }
        pendingPick = result
        try {
            startActivityForResult(intent, PICK_DESK_IMAGE)
        } catch (_: Exception) {
            pendingPick = null
            result.error("desk_picker", "无法打开系统图片选择器", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_DESK_IMAGE) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pendingPick ?: return
        pendingPick = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
        } else {
            deskImages.importImage(uri, result)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        pendingPick?.success(null)
        pendingPick = null
        deskImages.close()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun key(create: Boolean): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(alias, null) as? SecretKey)?.let { return it }
        check(create)
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .build())
        }.generateKey()
    }

    private fun encrypt(value: String): String {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key(true))
        return Base64.encodeToString(cipher.iv + cipher.doFinal(value.toByteArray(Charsets.UTF_8)), Base64.NO_WRAP)
    }

    private fun decrypt(value: String): String {
        val bytes = Base64.decode(value, Base64.NO_WRAP)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(false), GCMParameterSpec(128, bytes, 0, 12))
        return cipher.doFinal(bytes, 12, bytes.size - 12).toString(Charsets.UTF_8)
    }
}
