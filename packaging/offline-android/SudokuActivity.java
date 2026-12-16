package dev.karthik.sudoku;

import android.app.Activity;
import android.os.Bundle;
import android.content.res.Configuration;
import android.webkit.JavascriptInterface;
import android.view.HapticFeedbackConstants;
import android.view.View;
import android.view.WindowInsets;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.util.Collections;

// An offline origin gives CanvasKit and localStorage normal browser semantics.
// Every request is handled locally, including errors. The app has no INTERNET permission.
public final class SudokuActivity extends Activity {
    private static final String ORIGIN = "https://appassets.androidplatform.net/";
    private WebView game;

    private volatile boolean night;
    private static boolean isNight(Configuration config) {
        return (config.uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;
    }
    @Override public void onConfigurationChanged(Configuration config) {
        super.onConfigurationChanged(config);
        night = isNight(config);
    }

    // Only the bundled, network-disabled page is loaded. Expose just these UI actions.
    public final class Device {
        @JavascriptInterface public boolean isDark() { return night; }
        @JavascriptInterface public void pulse(String kind) {
            int effect = "lock".equals(kind) ? HapticFeedbackConstants.CLOCK_TICK :
                    ("solved".equals(kind) && android.os.Build.VERSION.SDK_INT >= 30
                    ? HapticFeedbackConstants.CONFIRM : HapticFeedbackConstants.VIRTUAL_KEY);
            game.post(() -> game.performHapticFeedback(effect));
        }
        @JavascriptInterface public void setBars(boolean dark) {
            game.post(() -> {
                int color = dark ? 0xff101722 : 0xffffffff;
                game.setBackgroundColor(color);
                getWindow().setStatusBarColor(color);
                getWindow().setNavigationBarColor(color);
                View decor = getWindow().getDecorView();
                int mask = View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
                int flags = decor.getSystemUiVisibility();
                decor.setSystemUiVisibility(dark ? flags & ~mask : flags | mask);
            });
        }
    }

    private static String mime(String name) {
        if (name.endsWith(".wasm")) return "application/wasm";
        if (name.endsWith(".js")) return "application/javascript";
        if (name.endsWith(".html")) return "text/html";
        if (name.endsWith(".json")) return "application/json";
        if (name.endsWith(".ttf")) return "font/ttf";
        if (name.endsWith(".otf")) return "font/otf";
        if (name.endsWith(".png")) return "image/png";
        return "application/octet-stream";
    }

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        game = new WebView(this);
        night = isNight(getResources().getConfiguration());
        Device device = new Device();
        game.addJavascriptInterface(device, "SudokuHost");
        device.setBars(night);
        WebSettings options = game.getSettings();
        options.setJavaScriptEnabled(true);
        options.setDomStorageEnabled(true);
        options.setAllowContentAccess(false);
        options.setAllowFileAccess(false);
        options.setBlockNetworkLoads(true);
        options.setTextZoom(100);
        game.setOverScrollMode(View.OVER_SCROLL_NEVER);
        game.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest req) {
                return !req.getUrl().toString().startsWith(ORIGIN);
            }
            @Override public WebResourceResponse shouldInterceptRequest(WebView view, WebResourceRequest req) {
                String path = req.getUrl().getPath();
                if (req.getUrl().toString().startsWith(ORIGIN) && path != null && !path.contains("..")) {
                    String name = path.equals("/") ? "index.html" : path.substring(1);
                    try {
                        return new WebResourceResponse(mime(name), null, getAssets().open(name));
                    } catch (IOException missing) {
                        // Do not fall through to network access.
                    }
                }
                return new WebResourceResponse("text/plain", "UTF-8", 404, "Not Found",
                        Collections.emptyMap(), new ByteArrayInputStream(new byte[0]));
            }
        });
        if (android.os.Build.VERSION.SDK_INT >= 35) {
            game.setOnApplyWindowInsetsListener((v, insets) -> {
                android.graphics.Insets bars = insets.getInsets(WindowInsets.Type.systemBars()
                        | WindowInsets.Type.displayCutout());
                v.setPadding(bars.left, bars.top, bars.right, bars.bottom);
                return WindowInsets.CONSUMED;
            });
        }
        setContentView(game);
        game.loadUrl(ORIGIN);
    }
    @Override protected void onPause() {
        game.onPause();
        super.onPause();
    }
    @Override protected void onResume() {
        super.onResume();
        game.onResume();
    }
    @Override protected void onDestroy() {
        ((android.view.ViewGroup)game.getParent()).removeView(game);
        game.destroy();
        super.onDestroy();
    }
}
