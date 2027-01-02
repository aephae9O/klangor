package com.klangor.tailscale;

import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.ConnectivityManager;
import android.net.LinkAddress;
import android.net.LinkProperties;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;

import androidx.annotation.NonNull;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

public class KlangorTailscalePlugin implements FlutterPlugin, MethodChannel.MethodCallHandler {
    private static final String PACKAGE = "com.tailscale.ipn";
    private static final long TIMEOUT_MS = 10000;
    private static final long POLL_MS = 250;

    private final Handler handler = new Handler(Looper.getMainLooper());
    private Context context;
    private MethodChannel channel;

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        context = binding.getApplicationContext();
        channel = new MethodChannel(binding.getBinaryMessenger(), "com.klangor.app/tailscale");
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
        handler.removeCallbacksAndMessages(null);
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        if (!call.method.equals("ensureConnected")) {
            result.notImplemented();
            return;
        }
        if (isConnected()) {
            result.success("already_on");
            return;
        }
        try {
            context.getPackageManager().getPackageInfo(PACKAGE, 0);
        } catch (PackageManager.NameNotFoundException e) {
            result.success("not_installed");
            return;
        }
        Intent intent = new Intent(PACKAGE + ".CONNECT_VPN");
        intent.setComponent(new ComponentName(PACKAGE, PACKAGE + ".IPNReceiver"));
        intent.addFlags(Intent.FLAG_INCLUDE_STOPPED_PACKAGES | Intent.FLAG_RECEIVER_FOREGROUND);
        context.sendBroadcast(intent);
        waitUntilConnected(SystemClock.elapsedRealtime() + TIMEOUT_MS, result);
    }

    private void waitUntilConnected(long deadline, MethodChannel.Result result) {
        if (isConnected()) {
            result.success("turned_on");
        } else if (SystemClock.elapsedRealtime() >= deadline) {
            result.success("timeout");
        } else {
            handler.postDelayed(() -> waitUntilConnected(deadline, result), POLL_MS);
        }
    }

    /** True if a VPN with a Tailscale address (100.64.0.0/10) is up. */
    @SuppressWarnings("deprecation") // getAllNetworks: simplest one-shot query
    private boolean isConnected() {
        ConnectivityManager cm =
            (ConnectivityManager) context.getSystemService(Context.CONNECTIVITY_SERVICE);
        for (Network network : cm.getAllNetworks()) {
            NetworkCapabilities caps = cm.getNetworkCapabilities(network);
            LinkProperties link = cm.getLinkProperties(network);
            if (caps == null || link == null
                || !caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) continue;
            for (LinkAddress address : link.getLinkAddresses()) {
                byte[] b = address.getAddress().getAddress();
                if (b.length == 4 && b[0] == 100 && (b[1] & 0xC0) == 64) return true;
            }
        }
        return false;
    }
}
