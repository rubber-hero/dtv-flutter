package dtv.mobile.flutter

import android.annotation.SuppressLint
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.view.Gravity
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.LinearLayout
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity

class BilibiliLoginActivity : AppCompatActivity() {
  companion object {
    const val EXTRA_COOKIE = "cookie"
    private const val LOGIN_URL = "https://passport.bilibili.com/login"
    private const val PROBE_URL_1 = "https://www.bilibili.com"
    private const val PROBE_URL_2 = "https://passport.bilibili.com"
  }

  private lateinit var webView: WebView
  private lateinit var statusView: TextView
  private val cookieManager: CookieManager by lazy {
    CookieManager.getInstance().apply { setAcceptCookie(true) }
  }

  private fun hasRequiredCookies(cookieHeader: String?): Boolean {
    val raw = cookieHeader?.lowercase().orEmpty()
    return raw.contains("sessdata=") && raw.contains("bili_jct=")
  }

  private fun probeAndFinishIfReady(forceNotifyMissing: Boolean = false) {
    val merged = listOfNotNull(
      cookieManager.getCookie(PROBE_URL_1)?.trim()?.takeIf { it.isNotBlank() },
      cookieManager.getCookie(PROBE_URL_2)?.trim()?.takeIf { it.isNotBlank() },
    ).distinct().joinToString("; ").trim().ifBlank { null }

    if (hasRequiredCookies(merged)) {
      statusView.text = "已获取 B站 登录态"
      setResult(RESULT_OK, Intent().putExtra(EXTRA_COOKIE, merged))
      finish()
    } else if (forceNotifyMissing) {
      statusView.text = "尚未检测到登录完成，请先登录 B站 账号"
    }
  }

  @SuppressLint("SetJavaScriptEnabled")
  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)

    val root = LinearLayout(this).apply {
      orientation = LinearLayout.VERTICAL
      setBackgroundColor(Color.parseColor("#0B0D12"))
      fitsSystemWindows = true
    }

    val topBar = LinearLayout(this).apply {
      orientation = LinearLayout.HORIZONTAL
      gravity = Gravity.CENTER_VERTICAL
      setPadding(36, 28, 36, 24)
      setBackgroundColor(Color.parseColor("#11151E"))
    }

    val closeBtn = TextView(this).apply {
      text = "关闭"
      textSize = 15f
      setTextColor(Color.parseColor("#94A3B8"))
      setPadding(16, 12, 24, 12)
      setOnClickListener {
        setResult(RESULT_CANCELED)
        finish()
      }
    }

    statusView = TextView(this).apply {
      text = "B站网页登录"
      textSize = 16f
      setTextColor(Color.WHITE)
      gravity = Gravity.CENTER
      layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
    }

    val doneBtn = TextView(this).apply {
      text = "完成"
      textSize = 15f
      setTextColor(Color.parseColor("#A3E635"))
      setPadding(24, 12, 16, 12)
      setOnClickListener { probeAndFinishIfReady(forceNotifyMissing = true) }
    }

    topBar.addView(closeBtn)
    topBar.addView(statusView)
    topBar.addView(doneBtn)

    webView = WebView(this).apply {
      layoutParams = LinearLayout.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT,
        0,
        1f,
      )
      settings.javaScriptEnabled = true
      settings.domStorageEnabled = true
      settings.userAgentString = settings.userAgentString + " DTV-Mobile"
      webViewClient = object : WebViewClient() {
        override fun onPageFinished(view: WebView?, url: String?) {
          probeAndFinishIfReady(forceNotifyMissing = false)
        }
      }
    }

    runCatching { cookieManager.setAcceptThirdPartyCookies(webView, true) }

    root.addView(topBar)
    root.addView(webView)
    setContentView(root)

    webView.loadUrl(LOGIN_URL)
  }

  override fun onDestroy() {
    runCatching {
      webView.stopLoading()
      webView.destroy()
    }
    super.onDestroy()
  }
}
