package com.tecnicerca.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        // PBKDF2 conserva la protección de las cuentas y no bloquea el hilo de UI.
        MethodChannel(
            messenger,
            "tecnicerca/password",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        ).setMethodCallHandler { call, result ->
            if (call.method != "derive") {
                result.notImplemented()
            } else {
                val password = call.argument<String>("password")
                val salt = call.argument<ByteArray>("salt")
                if (password == null || salt == null || salt.size != 32) {
                    result.error("INVALID_INPUT", "Datos de credenciales inválidos", null)
                } else {
                    val spec = PBEKeySpec(password.toCharArray(), salt, 600000, 256)
                    try {
                        result.success(SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded)
                    } catch (_: Exception) {
                        result.error("KDF_UNAVAILABLE", "Usa la implementación compatible de PBKDF2", null)
                    } finally {
                        spec.clearPassword()
                    }
                }
            }
        }
    }
}
