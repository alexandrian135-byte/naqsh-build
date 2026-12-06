package com.abaza.naqsh;

import android.content.ContentResolver;
import android.content.ContentUris;
import android.content.ContentValues;
import android.database.Cursor;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.net.Uri;
import android.provider.DocumentsContract;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.provider.MediaStore;

import androidx.annotation.NonNull;

import ai.onnxruntime.OnnxTensor;
import ai.onnxruntime.OrtEnvironment;
import ai.onnxruntime.OrtSession;

import com.google.android.gms.tasks.Tasks;
import com.google.mlkit.vision.common.InputImage;
import com.google.mlkit.vision.segmentation.subject.SubjectSegmentation;
import com.google.mlkit.vision.segmentation.subject.SubjectSegmentationResult;
import com.google.mlkit.vision.segmentation.subject.SubjectSegmenter;
import com.google.mlkit.vision.segmentation.subject.SubjectSegmenterOptions;

import java.io.ByteArrayOutputStream;
import java.nio.FloatBuffer;


import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.TimeUnit;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends FlutterActivity {
    private static final String CHANNEL = "naqsh/native";
    private static final int REQ_PICK = 4711;

    private MethodChannel.Result pickResult;
    private OrtEnvironment ortEnv;
    private final Map<String, OrtSession> ortSessions = new HashMap<>();
    private final Map<String, String> ortInputs = new HashMap<>();
    private static final int SZ = 320;
    // Alpha hardening for the bundled-model path: component membership, then a
    // contrast curve so subject interior goes fully opaque, background fully
    // clear, and only a narrow soft edge remains.
    private static final float BIN_T = 0.20f;
    private static final float HARD_LO = 0.12f;
    private static final float HARD_HI = 0.45f;

    @Override
    protected void onCreate(Bundle b) {
        // a second check, in case this activity is reached some way other than the launcher
        if (!SigCheck.ok(this)) {
            super.onCreate(b);
            finish();
            return;
        }
        super.onCreate(b);
    }

    /** Loads a bundled ONNX model from assets. No Play services, no network. */
    private synchronized OrtSession ensureModel(String asset) {
        OrtSession s = ortSessions.get(asset);
        if (s != null) return s;
        try (InputStream in = getAssets().open(asset)) {
            ByteArrayOutputStream bo = new ByteArrayOutputStream();
            byte[] buf = new byte[65536];
            int n;
            while ((n = in.read(buf)) > 0) bo.write(buf, 0, n);
            if (ortEnv == null) ortEnv = OrtEnvironment.getEnvironment();
            OrtSession.SessionOptions so = new OrtSession.SessionOptions();
            so.setIntraOpNumThreads(4);
            s = ortEnv.createSession(bo.toByteArray(), so);
            ortSessions.put(asset, s);
            ortInputs.put(asset, s.getInputNames().iterator().next());
            return s;
        } catch (Throwable t) {
            return null;
        }
    }

    private synchronized boolean ensureModel() {
        return ensureModel("u2netp.onnx") != null;
    }

    /** Runs one bundled ONNX model on the bitmap, normalizing its output to 0..1. */
    private float[] runOnnx(String asset, Bitmap bmp, int sw, int sh, boolean imagenetNorm, boolean zeroOne) {
        OrtSession s = ensureModel(asset);
        if (s == null) return null;
        Bitmap sm = Bitmap.createScaledBitmap(bmp, sw, sh, true);
        int[] px = new int[sw * sh];
        sm.getPixels(px, 0, sw, 0, 0, sw, sh);
        float[] mean = {0.485f, 0.456f, 0.406f};
        float[] std = {0.229f, 0.224f, 0.225f};
        FloatBuffer fb = FloatBuffer.allocate(3 * sw * sh);
        for (int c = 0; c < 3; c++) {
            int shift = 16 - 8 * c;
            for (int k = 0; k < sw * sh; k++) {
                float v = ((px[k] >> shift) & 0xFF) / 255f;
                if (imagenetNorm) v = (v - mean[c]) / std[c];
                else if (!zeroOne) v = (v - 0.5f) / 0.5f;
                fb.put(v);
            }
        }
        fb.rewind();
        try (OnnxTensor t = OnnxTensor.createTensor(ortEnv, fb, new long[]{1, 3, sh, sw});
             OrtSession.Result r = s.run(java.util.Collections.singletonMap(ortInputs.get(asset), t))) {
            float[][][][] out = (float[][][][]) r.get(0).getValue();
            float[] mask = new float[sw * sh];
            for (int y = 0; y < sh; y++) System.arraycopy(out[0][0][y], 0, mask, y * sw, sw);
            return mask;
        } catch (Throwable t) {
            return null;
        }
    }

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), CHANNEL)
                .setMethodCallHandler((call, result) -> {
                    try {
                        switch (call.method) {
                            case "pickImages":
                                pick(Boolean.TRUE.equals(call.argument("multiple")), result);
                                break;
                            case "modelStatus":
                                modelStatus(result);
                                break;
                            case "installModel":
                                installModel(result);
                                break;
                            case "segment":
                                segment((String) call.argument("path"), (String) call.argument("engine"), result);
                                break;
                            case "saveFile":
                                saveFile((String) call.argument("name"), (byte[]) call.argument("bytes"),
                                        (String) call.argument("mime"), result);
                                break;
                            case "filesDir":
                                result.success(getFilesDir().getAbsolutePath());
                                break;
                            case "openFolder":
                                openFolder(result);
                                break;
                            case "copyImage":
                                copyImage((String) call.argument("name"), result);
                                break;
                            case "cacheDir":
                                result.success(getCacheDir().getAbsolutePath());
                                break;
                            default:
                                result.notImplemented();
                        }
                    } catch (Throwable t) {
                        result.error("native", t.getClass().getSimpleName(), null);
                    }
                });
    }

    // ---- picking -------------------------------------------------------

    private void pick(boolean multiple, MethodChannel.Result result) {
        if (pickResult != null) {
            result.error("busy", "pick already open", null);
            return;
        }
        pickResult = result;
        Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        i.addCategory(Intent.CATEGORY_OPENABLE);
        i.setType("image/*");
        i.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, multiple);
        startActivityForResult(i, REQ_PICK);
    }

    @Override
    protected void onActivityResult(int req, int code, Intent data) {
        if (req != REQ_PICK) {
            super.onActivityResult(req, code, data);
            return;
        }
        MethodChannel.Result r = pickResult;
        pickResult = null;
        if (r == null) return;
        final List<Uri> uris = new ArrayList<>();
        if (code == RESULT_OK && data != null) {
            if (data.getClipData() != null) {
                for (int k = 0; k < data.getClipData().getItemCount(); k++) {
                    uris.add(data.getClipData().getItemAt(k).getUri());
                }
            } else if (data.getData() != null) {
                uris.add(data.getData());
            }
        }
        new Thread(() -> {
            final List<String> paths = new ArrayList<>();
            File dir = new File(getCacheDir(), "picked");
            dir.mkdirs();
            long stamp = System.currentTimeMillis();
            for (int k = 0; k < uris.size(); k++) {
                try (InputStream in = getContentResolver().openInputStream(uris.get(k))) {
                    if (in == null) continue;
                    File f = new File(dir, "p" + stamp + "_" + k);
                    try (OutputStream out = new FileOutputStream(f)) {
                        byte[] buf = new byte[65536];
                        int n;
                        while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
                    }
                    paths.add(f.getAbsolutePath());
                } catch (Throwable ignored) {
                }
            }
            runOnUiThread(() -> r.success(paths));
        }).start();
    }

    // ---- ML Kit subject segmentation ----------------------------------

    private void modelStatus(MethodChannel.Result result) {
        new Thread(() -> {
            final String st = ensureModel() ? "ready" : "unavailable";
            runOnUiThread(() -> result.success(st));
        }).start();
    }

    private void installModel(MethodChannel.Result result) {
        modelStatus(result);
    }

    private void segment(String path, String engine, MethodChannel.Result result) {
        new Thread(() -> {
            final Map<String, Object> m = new HashMap<>();
            try {
                BitmapFactory.Options o = new BitmapFactory.Options();
                o.inPreferredConfig = Bitmap.Config.ARGB_8888;
                Bitmap bmp = BitmapFactory.decodeFile(path, o);
                if (bmp == null) {
                    m.put("status", "error");
                } else {
                    final int w = bmp.getWidth(), h = bmp.getHeight();
                    // the chosen engine first, then the rest of the chain
                    String[] chain = {"mlkit", "modnet", "u2net", "selfie"};
                    String[] order;
                    if (engine == null || engine.equals("auto")) {
                        order = chain;
                    } else {
                        java.util.ArrayList<String> l = new java.util.ArrayList<>();
                        l.add(engine);
                        for (String e : chain) if (!e.equals(engine)) l.add(e);
                        order = l.toArray(new String[0]);
                    }
                    byte[] mask = null;
                    String used = null;
                    boolean anyEmpty = false;
                    double bestCov = 2.0;
                    for (String e : order) {
                        try {
                            byte[] r;
                            if (e.equals("mlkit")) {
                                r = segmentMlkit(bmp);
                            } else {
                                r = segmentOnnx(e, bmp);
                            }
                            if (r != null && r.length > 0) {
                                // A mask that covers almost the whole poster is not a
                                // subject: ML Kit returns that on a full-bleed scene.
                                // Keep looking, and only take a clearly tighter mask.
                                double cov = coverage(r);
                                if (mask == null || (cov + 0.10 < bestCov && cov < 0.92)) {
                                    mask = r;
                                    used = e;
                                    bestCov = cov;
                                }
                                if (bestCov <= 0.60) break;
                            } else if (r != null) {
                                anyEmpty = true; // engine ran but found no subject
                            }
                        } catch (Throwable ignored) {
                        }
                    }
                    if (mask != null) {
                        m.put("status", "ok");
                        m.put("width", w);
                        m.put("height", h);
                        m.put("mask", mask);
                        m.put("engine", used);
                    } else if (anyEmpty) {
                        m.put("status", "empty");
                    } else {
                        m.put("status", "failed");
                    }
                }
            } catch (Throwable t) {
                m.clear();
                m.put("status", "failed");
            }
            runOnUiThread(() -> result.success(m));
        }).start();
    }

    /** Fraction of the mask that is subject, 0..1. */
    private static double coverage(byte[] a) {
        if (a == null || a.length == 0) return 0.0;
        int n = 0;
        for (byte b : a) if ((b & 0xFF) >= 128) n++;
        return (double) n / a.length;
    }

    /** One bundled ONNX engine: "modnet" (portrait matting), "u2net" (general
     *  saliency) or "selfie" (fast people). Returns the hardened alpha mask at
     *  the bitmap size, an empty array when the model found nothing, or null
     *  when the engine could not run. */
    private byte[] segmentOnnx(String engine, Bitmap bmp) {
        final int w = bmp.getWidth(), h = bmp.getHeight();
        float[] raw;
        int mw, mh;
        boolean normalize;
        if (engine.equals("modnet")) {
            // multiples of 32, long side ~640, alpha matte already in 0..1
            double k = Math.min(1.0, 640.0 / Math.max(w, h));
            mw = Math.max(32, (int) Math.round(w * k / 32.0) * 32);
            mh = Math.max(32, (int) Math.round(h * k / 32.0) * 32);
            raw = runOnnx("modnet.onnx", bmp, mw, mh, false, false);
            normalize = false;
        } else if (engine.equals("selfie")) {
            mw = 256;
            mh = 256;
            raw = runOnnx("selfie.onnx", bmp, mw, mh, false, true);
            normalize = false;
        } else {
            mw = SZ;
            mh = SZ;
            raw = runOnnx("u2netp.onnx", bmp, mw, mh, true, false);
            normalize = true;
        }
        if (raw == null) return null;
        float lo = Float.MAX_VALUE, hi = -Float.MAX_VALUE;
        for (float v : raw) { if (v < lo) lo = v; if (v > hi) hi = v; }
        if (hi - lo <= 1e-6f) return new byte[0];
        float[] nrm = new float[mw * mh];
        for (int i = 0; i < mw * mh; i++) {
            float v = raw[i];
            if (normalize) v = (v - lo) / (hi - lo);
            nrm[i] = v < 0f ? 0f : Math.min(v, 1f);
        }
        byte[] alpha = hardenMask(nrm, mw, mh);
        boolean any = false;
        for (byte b : alpha) { if ((b & 0xFF) >= 128) { any = true; break; } }
        if (!any) return new byte[0];
        byte[] outb = new byte[w * h];
        for (int y = 0; y < h; y++) {
            float fy = (y + 0.5f) * mh / h - 0.5f;
            int y0 = Math.max(0, Math.min(mh - 1, (int) Math.floor(fy)));
            int y1 = Math.min(mh - 1, y0 + 1);
            float wy = Math.max(0f, Math.min(1f, fy - y0));
            for (int x = 0; x < w; x++) {
                float fx = (x + 0.5f) * mw / w - 0.5f;
                int x0 = Math.max(0, Math.min(mw - 1, (int) Math.floor(fx)));
                int x1 = Math.min(mw - 1, x0 + 1);
                float wx = Math.max(0f, Math.min(1f, fx - x0));
                float a = (alpha[y0 * mw + x0] & 0xFF) * (1 - wx) + (alpha[y0 * mw + x1] & 0xFF) * wx;
                float b = (alpha[y1 * mw + x0] & 0xFF) * (1 - wx) + (alpha[y1 * mw + x1] & 0xFF) * wx;
                int q = Math.round(a * (1 - wy) + b * wy);
                outb[y * w + x] = (byte) (q < 0 ? 0 : Math.min(q, 255));
            }
        }
        return outb;
    }

    /** ML Kit subject segmentation. Returns a w*h alpha mask, or null when nothing
     *  usable came back (no Play services, module not installed yet, failure, empty
     *  mask) so the caller falls back to the bundled model. */
    private byte[] segmentMlkit(Bitmap bmp) throws Exception {
        final int w = bmp.getWidth(), h = bmp.getHeight();
        SubjectSegmenterOptions opts = new SubjectSegmenterOptions.Builder()
                .enableForegroundConfidenceMask()
                .build();
        SubjectSegmenter seg = SubjectSegmentation.getClient(opts);
        try {
            InputImage img = InputImage.fromBitmap(bmp, 0);
            SubjectSegmentationResult r = Tasks.await(seg.process(img), 20, TimeUnit.SECONDS);
            FloatBuffer fb = r.getForegroundConfidenceMask();
            if (fb == null || fb.remaining() != w * h) return null;
            byte[] out = new byte[w * h];
            boolean any = false;
            for (int i = 0; i < w * h; i++) {
                float c = fb.get(i);
                if (c >= 0.5f) any = true;
                int q = Math.round(c * 255f);
                out[i] = (byte) (q < 0 ? 0 : Math.min(q, 255));
            }
            return any ? out : null;
        } finally {
            seg.close();
        }
    }

    /** Hardens the normalized SZ x SZ mask: keeps large connected components,
     *  fills enclosed holes to full opacity, and maps what is left through a
     *  contrast curve so the interior is solid and the edge stays narrow. */
    private static byte[] hardenMask(float[] nrm, int W, int H) {
        final int n = W * H;
        // connected components (4-neighbour) of pixels above BIN_T
        int[] label = new int[n];
        int[] stack = new int[n];
        int[] sizes = new int[n + 1];
        int ncomp = 0;
        for (int i = 0; i < n; i++) {
            if (label[i] != 0 || nrm[i] < BIN_T) continue;
            ncomp++;
            int sp = 0;
            stack[sp++] = i;
            label[i] = ncomp;
            int size = 0;
            while (sp > 0) {
                int pp = stack[--sp];
                size++;
                int x = pp % W;
                if (x > 0 && label[pp - 1] == 0 && nrm[pp - 1] >= BIN_T) { label[pp - 1] = ncomp; stack[sp++] = pp - 1; }
                if (x < W - 1 && label[pp + 1] == 0 && nrm[pp + 1] >= BIN_T) { label[pp + 1] = ncomp; stack[sp++] = pp + 1; }
                if (pp >= W && label[pp - W] == 0 && nrm[pp - W] >= BIN_T) { label[pp - W] = ncomp; stack[sp++] = pp - W; }
                if (pp < n - W && label[pp + W] == 0 && nrm[pp + W] >= BIN_T) { label[pp + W] = ncomp; stack[sp++] = pp + W; }
            }
            sizes[ncomp] = size;
        }
        int largest = 0;
        for (int c = 1; c <= ncomp; c++) largest = Math.max(largest, sizes[c]);
        int minKeep = Math.max(192, largest / 6);
        boolean[] kept = new boolean[n];
        for (int i = 0; i < n; i++) {
            int l = label[i];
            kept[i] = l != 0 && (sizes[l] >= minKeep || sizes[l] == largest);
        }
        // flood fill the not-kept area from the borders; what it cannot reach
        // is an enclosed hole and becomes solid subject
        boolean[] seen = new boolean[n];
        int sp = 0;
        for (int x = 0; x < W; x++) {
            int a = x, b = x + (H - 1) * W;
            if (!kept[a] && !seen[a]) { seen[a] = true; stack[sp++] = a; }
            if (!kept[b] && !seen[b]) { seen[b] = true; stack[sp++] = b; }
        }
        for (int y = 0; y < H; y++) {
            int a = y * W, b = y * W + W - 1;
            if (!kept[a] && !seen[a]) { seen[a] = true; stack[sp++] = a; }
            if (!kept[b] && !seen[b]) { seen[b] = true; stack[sp++] = b; }
        }
        while (sp > 0) {
            int pp = stack[--sp];
            int x = pp % W;
            if (x > 0 && !kept[pp - 1] && !seen[pp - 1]) { seen[pp - 1] = true; stack[sp++] = pp - 1; }
            if (x < W - 1 && !kept[pp + 1] && !seen[pp + 1]) { seen[pp + 1] = true; stack[sp++] = pp + 1; }
            if (pp >= W && !kept[pp - W] && !seen[pp - W]) { seen[pp - W] = true; stack[sp++] = pp - W; }
            if (pp < n - W && !kept[pp + W] && !seen[pp + W]) { seen[pp + W] = true; stack[sp++] = pp + W; }
        }
        byte[] alpha = new byte[n];
        for (int i = 0; i < n; i++) {
            if (!kept[i]) {
                alpha[i] = (byte) (seen[i] ? 0 : 255); // enclosed hole -> solid
                continue;
            }
            float v = nrm[i];
            if (v >= HARD_HI) {
                alpha[i] = (byte) 255;
            } else if (v <= HARD_LO) {
                alpha[i] = 0;
            } else {
                float t = (v - HARD_LO) / (HARD_HI - HARD_LO);
                float sCurve = t * t * (3 - 2 * t);
                alpha[i] = (byte) Math.round(sCurve * 255f);
            }
        }
        return alpha;
    }

    // ---- saving -------------------------------------------------------

    /** يفتح مجلد التصدير في مدير الملفات. */
    private void openFolder(MethodChannel.Result result) {
        try {
            Uri uri = DocumentsContract.buildDocumentUri(
                    "com.android.externalstorage.documents", "primary:Download/Naqsh");
            Intent i = new Intent(Intent.ACTION_VIEW);
            i.setDataAndType(uri, DocumentsContract.Document.MIME_TYPE_DIR);
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(i);
            result.success(true);
        } catch (Throwable t) {
            result.success(false);
        }
    }

    /** ينسخ صورة محفوظة إلى الحافظة، لتلصق على الفولدر اللي بعده. */
    private void copyImage(String name, MethodChannel.Result result) {
        try {
            Uri collection = MediaStore.Downloads.EXTERNAL_CONTENT_URI;
            String[] proj = {MediaStore.MediaColumns._ID};
            String sel = MediaStore.MediaColumns.DISPLAY_NAME + "=?";
            try (Cursor c = getContentResolver().query(collection, proj, sel,
                    new String[]{name}, MediaStore.MediaColumns.DATE_ADDED + " DESC")) {
                if (c != null && c.moveToFirst()) {
                    Uri u = ContentUris.withAppendedId(collection, c.getLong(0));
                    ClipData clip = ClipData.newUri(getContentResolver(), name, u);
                    ClipboardManager cm = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);
                    cm.setPrimaryClip(clip);
                    result.success(true);
                    return;
                }
            }
            result.success(false);
        } catch (Throwable t) {
            result.success(false);
        }
    }

    private void saveFile(String name, byte[] bytes, String mime, MethodChannel.Result result) {
        new Thread(() -> {
            try {
                String where;
                if (Build.VERSION.SDK_INT >= 29) {
                    ContentResolver cr = getContentResolver();
                    ContentValues v = new ContentValues();
                    v.put(MediaStore.MediaColumns.DISPLAY_NAME, name);
                    v.put(MediaStore.MediaColumns.MIME_TYPE, mime);
                    v.put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/Naqsh");
                    Uri u = cr.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, v);
                    if (u == null) throw new Exception("insert");
                    try (OutputStream out = cr.openOutputStream(u)) {
                        out.write(bytes);
                    }
                    where = "Download/Naqsh/" + name;
                } else {
                    File dir = new File(getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS), "Naqsh");
                    dir.mkdirs();
                    File f = new File(dir, name);
                    try (OutputStream out = new FileOutputStream(f)) {
                        out.write(bytes);
                    }
                    where = f.getAbsolutePath();
                }
                final String w = where;
                runOnUiThread(() -> result.success(w));
            } catch (Throwable t) {
                runOnUiThread(() -> result.error("save", t.getClass().getSimpleName(), null));
            }
        }).start();
    }
}
