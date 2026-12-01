package com.veriff.cordova;

import javax.annotation.Nullable;
import javax.annotation.Nonnull;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.os.Bundle;
import android.util.Log;

import com.veriff.Branding;
import com.veriff.Configuration;
import com.veriff.Font;
import com.veriff.Result;
import com.veriff.Sdk;

import org.apache.cordova.CallbackContext;
import org.apache.cordova.CordovaPlugin;
import org.apache.cordova.PluginResult;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.Locale;

@SuppressWarnings("unused")
public class Veriff extends CordovaPlugin {

    private static final String LOG_TAG = "Veriff";

    private static final String STATUS_CANCELED = "STATUS_CANCELED";

    private static final String STATUS_DONE = "STATUS_DONE";

    private static final String STATUS_ERROR = "STATUS_ERROR";

    private static final String ERROR_UNABLE_TO_ACCESS_CAMERA = "UNABLE_TO_ACCESS_CAMERA";

    private static final String ERROR_UNABLE_TO_RECORD_AUDIO = "UNABLE_TO_RECORD_AUDIO";

    private static final String ERROR_UNABLE_TO_START_CAMERA = "UNABLE_TO_START_CAMERA";

    private static final String ERROR_UNSUPPORTED_SDK_VERSION = "UNSUPPORTED_SDK_VERSION";

    private static final String ERROR_SESSION = "SESSION_ERROR";

    private static final String ERROR_SETUP = "SETUP_ERROR";

    private static final String ERROR_NETWORK = "NETWORK_ERROR";

    private static final String ERROR_UNKNOWN = "UNKNOWN_ERROR";

    private static final String ERROR_NFC_DISABLED = "NFC_DISABLED";

    private static final String ERROR_DEVICE_HAS_NO_NFC = "DEVICE_HAS_NO_NFC";

    private static final String KEY_STATUS = "status";

    private static final String KEY_RESULT_ERROR = "error";
    private static final int VERIFF_REQUEST_CODE = 47239;

    @Nullable // Not null in reality
    private CallbackContext currentCallbackContext;

    public boolean execute(@Nonnull String action, @Nonnull JSONArray args, @Nonnull CallbackContext callbackContext) throws JSONException {
        if ("start".equals(action)) {
            start(args, callbackContext);
            return true;
        } else {
            return false;
        }
    }

    private void start(@Nonnull JSONArray args, @Nonnull CallbackContext callbackContext) throws JSONException {
        currentCallbackContext = callbackContext;
        String sessionUrl;
        Configuration configuration;

        try {
            sessionUrl = getSessionUrl(args);
            configuration = getConfiguration(args);
        } catch (JSONException e) {
            Log.e(LOG_TAG, "Failed to parse Veriff start parameters", e);
            currentCallbackContext.sendPluginResult(new PluginResult(PluginResult.Status.ERROR, createUnknownErrorResult()));
            return;
        }

        Intent intent;
        if (configuration != null) {
            intent = Sdk.createLaunchIntent(cordova.getActivity(), sessionUrl, configuration);
        } else {
            intent = Sdk.createLaunchIntent(cordova.getActivity(), sessionUrl);
        }

        cordova.startActivityForResult(this, intent, VERIFF_REQUEST_CODE);
    }

    public void onRestoreStateForActivityResult(@Nullable Bundle state, @Nonnull CallbackContext callbackContext) {
        currentCallbackContext = callbackContext;
    }

    public void onActivityResult(int requestCode, int resultCode, @Nullable Intent data) {
        CallbackContext callbackContext = currentCallbackContext;
        if (callbackContext == null) {
            Log.e(LOG_TAG, "Received onActivityResult but no callback context is set");
            return;
        }
        if (requestCode == VERIFF_REQUEST_CODE) {
            Result veriffResult = Result.fromResultIntent(data);
            if (veriffResult == null) {
                if (resultCode == Activity.RESULT_CANCELED) {
                    Log.i(LOG_TAG, "Received result RESULT_CANCELED from Veriff");
                    callbackContext.sendPluginResult(new PluginResult(PluginResult.Status.NO_RESULT, createUnknownErrorResult()));
                } else {
                    Log.w(LOG_TAG, "Received result " + resultCode + " from Veriff but could not parse result. Data: " + data);
                    callbackContext.sendPluginResult(new PluginResult(PluginResult.Status.ERROR, createUnknownErrorResult()));
                }
                return;
            }

            try {
                JSONObject resultObject = new JSONObject();
                resultObject.put(KEY_STATUS, statusToString(veriffResult.getStatus()));
                if (veriffResult.getError() != null) {
                    resultObject.put(KEY_RESULT_ERROR, codeToError(veriffResult.getError()));
                }

                callbackContext.sendPluginResult(new PluginResult(PluginResult.Status.OK, resultObject));
            } catch (JSONException e) {
                Log.e(KEY_STATUS, "Failed to parse Veriff result: " + veriffResult, e);

                callbackContext.sendPluginResult(new PluginResult(PluginResult.Status.ERROR, createUnknownErrorResult()));
            }
        }

    }

    private @Nonnull JSONObject createUnknownErrorResult() {
        JSONObject result = new JSONObject();
        try {
            result.put(KEY_STATUS, STATUS_ERROR);
            result.put(KEY_RESULT_ERROR, ERROR_UNKNOWN);
        } catch (JSONException e) {
            Log.e(KEY_STATUS, "Failed to create unknown error result", e);
        }
        return result;
    }

    private @Nonnull String getSessionUrl(@Nonnull JSONArray args) {
        return args.optString(0, "");
    }

    private @Nullable Configuration getConfiguration(@Nonnull JSONArray args) throws JSONException {
        JSONObject config = args.optJSONObject(1);
        if (config == null) {
            return null;
        } else {
            Configuration.Builder builder = new Configuration.Builder();
            if (config.has("locale")) {
                builder.locale(Locale.forLanguageTag(config.getString("locale")));
            }
            if (config.has("customIntroScreen")) {
                builder.customIntroScreen(config.getBoolean("customIntroScreen"));
            }
            if (config.has("vendorData")) {
                builder.vendorData(config.getString("vendorData"));
            }
            if (config.has("branding")) {
                builder.branding(getBranding(config.getJSONObject("branding")));
            }

            return builder.build();
        }
    }

    private @Nonnull Branding getBranding(@Nonnull JSONObject branding) throws JSONException {
        Branding.Builder builder = new Branding.Builder();
        if (branding.has("primary")) {
            builder.primary(parseColor(branding.getString("primary")));
        }

        if (branding.has("secondary")) {
            builder.secondary(parseColor(branding.getString("secondary")));
        }

        if (branding.has("background")) {
            builder.background(parseColor(branding.getString("background")));
        }

        if (branding.has("onBackground")) {
            builder.onBackground(parseColor(branding.getString("onBackground")));
        }

        if (branding.has("onBackgroundSecondary")) {
            builder.onBackgroundSecondary(parseColor(branding.getString("onBackgroundSecondary")));
        }

        if (branding.has("onBackgroundTertiary")) {
            builder.onBackgroundTertiary(parseColor(branding.getString("onBackgroundTertiary")));
        }

        if (branding.has("onPrimary")) {
            builder.onPrimary(parseColor(branding.getString("onPrimary")));
        }

        if (branding.has("cameraOverlay")) {
            builder.cameraOverlay(parseColor(branding.getString("cameraOverlay")));
        }

        if (branding.has("onCameraOverlay")) {
            builder.onCameraOverlay(parseColor(branding.getString("onCameraOverlay")));
        }

        if (branding.has("onCameraOverlaySecondary")) {
            builder.onCameraOverlaySecondary(parseColor(branding.getString("onCameraOverlaySecondary")));
        }

        if (branding.has("outline")) {
            builder.outline(parseColor(branding.getString("outline")));
        }

        if (branding.has("error")) {
            builder.error(parseColor(branding.getString("error")));
        }

        if (branding.has("success")) {
            builder.success(parseColor(branding.getString("success")));
        }

        if (branding.has("feedbackSuccess")) {
            builder.feedbackSuccess(parseColor(branding.getString("feedbackSuccess")));
        }

        if (branding.has("onFeedbackSuccess")) {
            builder.onFeedbackSuccess(parseColor(branding.getString("onFeedbackSuccess")));
        }

        if (branding.has("feedbackError")) {
            builder.feedbackError(parseColor(branding.getString("feedbackError")));
        }

        if (branding.has("onFeedbackError")) {
            builder.onFeedbackError(parseColor(branding.getString("onFeedbackError")));
        }

        if (branding.has("onSecondary")) {
            builder.onSecondary(parseColor(branding.getString("onSecondary")));
        }

        if (branding.has("buttonRadius")) {
            builder.buttonRadius((float)branding.getDouble("buttonRadius"));
        }

        if (branding.has("logo")) {
            builder.logo(getDrawableId(branding.getString("logo")));
        }

        if (branding.has("androidFont")) {
            builder.font(getFont(branding.getJSONObject("androidFont")));
        }

        if (branding.has("notificationIcon")) {
            builder.notificationIcon(getDrawableId(branding.getString("notificationIcon")));
        }

        return builder.build();
    }

    private @Nonnull Font getFont(JSONObject fontConfig) throws JSONException {
        Font.Builder builder = new Font.Builder();

        if (fontConfig.has("regular")) {
            builder.setRegular(getFontId(fontConfig.getString("regular")));
        }
        if (fontConfig.has("medium")) {
            builder.setMedium(getFontId(fontConfig.getString("medium")));
        }
        if (fontConfig.has("bold")) {
            builder.setBold(getFontId(fontConfig.getString("bold")));
        }

        return builder.build();
    }

    private int parseColor(@Nullable String hexColor) {
        if (hexColor == null) {
            return 0;
        } else if (hexColor.startsWith("#")) {
            return parseColor(hexColor.substring(1));
        } else {
            long color = Long.parseLong(hexColor, 16);
            int a = 255;
            if (hexColor.length() > 6) {
                a = (int)(color >>> 24 & 255L);
                color &= 16777215L;
            }

            int r = (int)(color >>> 16) & 255;
            int g = (int)(color >>> 8) & 255;
            int b = (int)(color) & 255;
            return Color.argb(a, r, g, b);
        }
    }

    private int getFontId(@Nonnull String name) {
        return getResourceId(name, "font");
    }

    private int getDrawableId(@Nonnull String name) {
        return getResourceId(name, "drawable");
    }

    @SuppressLint("DiscouragedApi") // Resources.getIdentifier(..)
    private int getResourceId(@Nonnull String name, @Nonnull String type) {
        String nameWithoutExtension = removeFileExtension(name);
        return cordova.getContext().getResources().getIdentifier(nameWithoutExtension, type, cordova.getContext().getPackageName());
    }

    private @Nonnull String removeFileExtension(@Nonnull String fileName) {
        int dotIndex = fileName.lastIndexOf('.');
        if (dotIndex != -1) {
            return fileName.substring(0, dotIndex);
        } else {
            return fileName;
        }
    }

    private @Nonnull String codeToError(@Nullable Result.Error error) {
        if (error != null) {
            switch (error) {
                case UNABLE_TO_ACCESS_CAMERA:
                    return ERROR_UNABLE_TO_ACCESS_CAMERA;
                case UNABLE_TO_RECORD_AUDIO:
                    return ERROR_UNABLE_TO_RECORD_AUDIO;
                case UNABLE_TO_START_CAMERA:
                    return ERROR_UNABLE_TO_START_CAMERA;
                case UNSUPPORTED_SDK_VERSION:
                    return ERROR_UNSUPPORTED_SDK_VERSION;
                case DEVICE_HAS_NO_NFC:
                    return ERROR_DEVICE_HAS_NO_NFC;
                case NFC_DISABLED:
                    return ERROR_NFC_DISABLED;
                case SESSION_ERROR:
                    return ERROR_SESSION;
                case NETWORK_ERROR:
                    return ERROR_NETWORK;
                case SETUP_ERROR:
                    return ERROR_SETUP;
                case MIC_UNAVAILABLE:
                case DOCUMENT_HAS_NO_NFC:
                case NFC_SCAN_ERROR:
                case UNKNOWN_ERROR:
                    return ERROR_UNKNOWN;
            }
        }
        return ERROR_UNKNOWN;
    }

    private @Nonnull String statusToString(@Nullable Result.Status status) {
        if (status != null) {
            switch (status) {
                case DONE:
                    return STATUS_DONE;
                case CANCELED:
                    return STATUS_CANCELED;
                case ERROR:
                    return STATUS_ERROR;
            }
        }
        return STATUS_ERROR;
    }
}
