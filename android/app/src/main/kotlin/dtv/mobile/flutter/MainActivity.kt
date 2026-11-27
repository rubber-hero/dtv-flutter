package dtv.mobile.flutter

import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterFragmentActivity() {
  private var bridgeHandler: DtvBridgeHandler? = null

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    val messenger = flutterEngine.dartExecutor.binaryMessenger
    bridgeHandler?.dispose()
    bridgeHandler = DtvBridgeHandler(this, messenger)
    flutterEngine.platformViewsController.registry.registerViewFactory(
      "dtv.mobile/exo_player",
      DtvExoPlayerViewFactory(messenger),
    )
  }

  @Deprecated("Deprecated in Java")
  override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
    if (bridgeHandler?.onActivityResult(requestCode, resultCode, data) == true) {
      return
    }
    super.onActivityResult(requestCode, resultCode, data)
  }

  override fun onRequestPermissionsResult(
    requestCode: Int,
    permissions: Array<out String>,
    grantResults: IntArray,
  ) {
    if (bridgeHandler?.onRequestPermissionsResult(requestCode, grantResults) == true) {
      return
    }
    super.onRequestPermissionsResult(requestCode, permissions, grantResults)
  }

  override fun onDestroy() {
    bridgeHandler?.dispose()
    bridgeHandler = null
    super.onDestroy()
  }
}
