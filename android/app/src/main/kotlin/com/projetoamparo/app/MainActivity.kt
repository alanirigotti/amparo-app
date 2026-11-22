package com.projetoamparo.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "amparo/app_info")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "installedVersion" -> {
                        @Suppress("DEPRECATION")
                        val info = packageManager.getPackageInfo(packageName, 0)
                        @Suppress("DEPRECATION")
                        val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
                        result.success("${info.versionName} ($code)")
                    }
                    "hasInternet" -> {
                        val manager = getSystemService(CONNECTIVITY_SERVICE) as ConnectivityManager
                        val capabilities = manager.getNetworkCapabilities(manager.activeNetwork)
                        result.success(capabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
