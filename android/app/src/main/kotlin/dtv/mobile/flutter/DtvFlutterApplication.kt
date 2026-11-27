package dtv.mobile.flutter

import android.app.Application
import dtv.mobile.platform.app.installAppForegroundTracker

class DtvFlutterApplication : Application() {
  override fun onCreate() {
    super.onCreate()
    installAppForegroundTracker(this)
  }
}
