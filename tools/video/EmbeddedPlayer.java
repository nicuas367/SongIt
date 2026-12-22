package org.songit;

import android.app.Activity;
import android.view.ViewGroup;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.webkit.WebResourceRequest;
import android.widget.FrameLayout;
import android.content.Intent;
import android.content.ActivityNotFoundException;

public final class EmbeddedPlayer {
    private volatile String clock = "";
    private WebView web;
    private Activity activity;
    private final Runnable tick = new Runnable() {
        public void run() {
            if (web == null) return;
            String value = web.getTitle();
            if (value != null && (value.startsWith("clock:") || value.startsWith("error:"))) clock = value;
            web.postDelayed(this, 32);
        }
    };

    public String sample() { return clock; }

    public void mount(Activity host, int height, String page) {
        activity = host;
        host.runOnUiThread(() -> {
            web = new WebView(host);
            web.getSettings().setJavaScriptEnabled(true);
            web.getSettings().setDomStorageEnabled(true);
            web.getSettings().setAllowFileAccess(false);
            web.setWebViewClient(new WebViewClient() {
                @Override public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                    if (!request.isForMainFrame()) return false;
                    if ("https".equals(request.getUrl().getScheme()) && request.hasGesture()) {
                        try { host.startActivity(new Intent(Intent.ACTION_VIEW, request.getUrl())); }
                        catch (ActivityNotFoundException ignored) {}
                    }
                    return true;
                }
            });
            host.addContentView(web, new FrameLayout.LayoutParams(-1, height));
            web.loadDataWithBaseURL("https://" + host.getPackageName() + "/", page, "text/html", "UTF-8", null);
            tick.run();
        });
    }

    public void pause() {
        activity.runOnUiThread(() -> {
            if (web != null) web.evaluateJavascript("if(typeof p!=='undefined' && p.pauseVideo)p.pauseVideo()", null);
        });
    }

    public void close() {
        activity.runOnUiThread(() -> {
            if (web == null) return;
            web.removeCallbacks(tick);
            ((ViewGroup)web.getParent()).removeView(web);
            web.destroy();
            web = null;
        });
    }
}
