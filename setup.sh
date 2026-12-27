#!/bin/bash
set -e

MF=$(find AntiReflectionV6/app/src/main/java -name "MainActivity.*" | head -n 1)
PKG=$(grep "^package " "$MF")
DIR=$(dirname "$MF")
rm -f "$MF"

# 1. Clean & Create Safe Vector App Icon (PNG/Vector compatible)
rm -rf AntiReflectionV6/app/src/main/res/mipmap-anydpi-v26
mkdir -p AntiReflectionV6/app/src/main/res/drawable
printf '<vector xmlns:android="http://android.com" android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108"><path android:fillColor="#0B1120" android:pathData="M0,0h108v108h-108z"/><path android:fillColor="#38BDF8" android:pathData="M54,18A36,36 0 1,1 54,90A36,36 0 1,1 54,18Z"/><path android:fillColor="#020617" android:pathData="M54,28A26,26 0 1,1 54,80A26,26 0 1,1 54,28Z"/><path android:fillColor="#F59E0B" android:pathData="M54,38A16,16 0 1,1 54,70A16,16 0 1,1 54,38Z"/><path android:fillColor="#FFFFFF" android:pathData="M60,42A4,4 0 1,1 60,50A4,4 0 1,1 60,42Z"/></vector>' > AntiReflectionV6/app/src/main/res/drawable/auracam_logo.xml

# 2. Write Ultra-Stable AuraCam Pro MainActivity.kt (Using PreviewView + Real-time Effects + AI Capture)
cat << EOF > "$DIR/MainActivity.kt"
$PKG

import android.Manifest
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.*
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.*
import android.provider.MediaStore
import android.view.*
import android.widget.*
import androidx.appcompat.app.AppCompatActivity
import androidx.camera.core.*
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import java.io.File
import java.util.concurrent.Executors

class MainActivity : AppCompatActivity() {

    private lateinit var previewView: PreviewView
    private lateinit var filterTintOverlay: View
    private lateinit var gridOverlay: View
    private lateinit var timerTxt: TextView
    private lateinit var zBadge: TextView
    private lateinit var zBar: SeekBar
    private lateinit var pBar: SeekBar
    private lateinit var modeLbl: TextView
    private lateinit var thumbView: ImageView

    private var cam: androidx.camera.core.Camera? = null
    private var imgCapture: ImageCapture? = null
    private var lens = CameraSelector.LENS_FACING_BACK
    private var flashOn = false
    private var gridOn = true
    private var aiPro = true
    private var timerSec = 0
    private var power = 0.65f
    private var zoom = 1.0f
    private var minZ = 1.0f
    private var maxZ = 8.0f
    private var mode = "ANTI_GLARE"
    private var lastUri: Uri? = null
    private val exec = Executors.newSingleThreadExecutor()
    private lateinit var sgd: ScaleGestureDetector

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        try { supportActionBar?.hide() } catch (_: Exception) {}
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        val root = FrameLayout(this).apply { setBackgroundColor(Color.BLACK) }

        // Hardware Accelerated Smooth Live Camera View (Zero Lag & Zero Crash)
        previewView = PreviewView(this).apply {
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            scaleType = PreviewView.ScaleType.FILL_CENTER
            layoutParams = FrameLayout.LayoutParams(-1, -1)
        }
        root.addView(previewView)

        // Live Optical Filter Overlay
        filterTintOverlay = View(this).apply {
            layoutParams = FrameLayout.LayoutParams(-1, -1)
            setBackgroundColor(Color.TRANSPARENT)
        }
        root.addView(filterTintOverlay)

        // 3x3 Pro Grid
        gridOverlay = object : View(this) {
            val p = Paint().apply { color = Color.parseColor("#55FFFFFF"); strokeWidth = 2f }
            override fun onDraw(c: Canvas) {
                val w = width.toFloat(); val h = height.toFloat()
                c.drawLine(w/3f, 0f, w/3f, h, p); c.drawLine(2f*w/3f, 0f, 2f*w/3f, h, p)
                c.drawLine(0f, h/3f, w, h/3f, p); c.drawLine(0f, 2f*h/3f, w, 2f*h/3f, p)
            }
        }.apply { layoutParams = FrameLayout.LayoutParams(-1, -1) }
        root.addView(gridOverlay)

        timerTxt = TextView(this).apply {
            textSize = 70f; setTextColor(Color.WHITE); gravity = Gravity.CENTER; visibility = View.GONE
            layoutParams = FrameLayout.LayoutParams(-1, -1)
        }
        root.addView(timerTxt)

        // Pinch Zoom + Tap Light Lock
        sgd = ScaleGestureDetector(this, object : ScaleGestureDetector.SimpleOnScaleGestureListener() {
            override fun onScale(d: ScaleGestureDetector): Boolean {
                setZoom((zoom * d.scaleFactor).coerceIn(minZ, maxZ)); return true
            }
        })
        previewView.setOnTouchListener { v, e ->
            sgd.onTouchEvent(e)
            if (e.action == MotionEvent.ACTION_UP && !sgd.isInProgress) {
                try {
                    val pt = previewView.meteringPointFactory.createPoint(e.x, e.y)
                    cam?.cameraControl?.startFocusAndMetering(
                        FocusMeteringAction.Builder(pt, FocusMeteringAction.FLAG_AE or FocusMeteringAction.FLAG_AF).build()
                    )
                    Toast.makeText(this, "🎯 Light & Focus Locked", Toast.LENGTH_SHORT).show()
                } catch (_: Exception) {}
            }; true
        }

        // Top Symbol Bar
        val top = LinearLayout(this).apply {
            gravity = Gravity.CENTER; setBackgroundColor(Color.parseColor("#77000000")); setPadding(16, 44, 16, 16)
            layoutParams = FrameLayout.LayoutParams(-1, -2, Gravity.TOP)
        }
        fun symBtn(sym: String, onClick: (TextView) -> Unit): TextView = TextView(this).apply {
            text = sym; textSize = 20f; gravity = Gravity.CENTER; setTextColor(Color.WHITE)
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Color.parseColor("#44FFFFFF")) }
            layoutParams = LinearLayout.LayoutParams(108, 108).apply { setMargins(14, 0, 14, 0) }
            setOnClickListener { onClick(this) }
        }

        top.addView(symBtn("⚡") { v -> flashOn = !flashOn; try { cam?.cameraControl?.enableTorch(flashOn) } catch (_: Exception) {}; v.setTextColor(if (flashOn) Color.YELLOW else Color.WHITE) })
        top.addView(symBtn("⊞") { v -> gridOn = !gridOn; gridOverlay.visibility = if (gridOn) View.VISIBLE else View.GONE; v.setTextColor(if (gridOn) Color.CYAN else Color.WHITE) })
        top.addView(symBtn("✨") { v -> aiPro = !aiPro; v.setTextColor(if (aiPro) Color.CYAN else Color.GRAY); Toast.makeText(this, if (aiPro) "✨ AI Clarity ON" else "AI OFF", Toast.LENGTH_SHORT).show() })
        top.addView(symBtn("⏱") { v -> timerSec = when (timerSec) { 0 -> 3; 3 -> 10; else -> 0 }; v.text = if (timerSec == 0) "⏱" else "\${timerSec}s"; v.setTextColor(if (timerSec > 0) Color.YELLOW else Color.WHITE) })
        top.addView(symBtn("🔄") { lens = if (lens == CameraSelector.LENS_FACING_BACK) CameraSelector.LENS_FACING_FRONT else CameraSelector.LENS_FACING_BACK; startCam() })
        root.addView(top)

        // Bottom Controls
        val bot = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; setBackgroundColor(Color.parseColor("#DD090D16")); setPadding(24, 16, 24, 34)
            layoutParams = FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM)
        }

        val zRow = LinearLayout(this).apply { gravity = Gravity.CENTER }
        zBadge = TextView(this).apply { text = "1.0x"; setTextColor(Color.YELLOW); textSize = 13f; setPadding(12,4,12,4) }
        zRow.addView(zBadge)
        listOf(0.6f, 1.0f, 2.0f, 4.0f, 8.0f).forEach { zVal ->
            zRow.addView(TextView(this).apply {
                text = "\${zVal}x"; textSize = 12f; setTextColor(Color.WHITE); gravity = Gravity.CENTER
                background = GradientDrawable().apply { cornerRadius = 30f; setColor(Color.parseColor("#33FFFFFF")) }
                layoutParams = LinearLayout.LayoutParams(110, 64).apply { setMargins(8, 0, 8, 8) }
                setOnClickListener { setZoom(zVal.coerceIn(minZ, maxZ)) }
            })
        }
        bot.addView(zRow)

        zBar = SeekBar(this).apply {
            max = 100; setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(s: SeekBar?, p: Int, u: Boolean) { if (u) setZoom(minZ + (p / 100f) * (maxZ - minZ)) }
                override fun onStartTrackingTouch(s: SeekBar?) {}; override fun onStopTrackingTouch(s: SeekBar?) {}
            })
        }
        bot.addView(zBar)

        val fScroll = HorizontalScrollView(this).apply { isHorizontalScrollBarEnabled = false }
        val fRow = LinearLayout(this)
        listOf("🛡 Anti-Glare" to "ANTI_GLARE", "✨ AI Natural" to "NATURAL", "💆 Face Beauty" to "BEAUTY", "🌙 Night Pro" to "NIGHT", "🌈 Vivid HDR" to "VIVID", "🎬 Cinema B&W" to "BW").forEach { (lbl, m) ->
            fRow.addView(TextView(this).apply {
                text = lbl; textSize = 12f; setTextColor(Color.WHITE); gravity = Gravity.CENTER
                background = GradientDrawable().apply { cornerRadius = 40f; setColor(Color.parseColor("#1E293B")) }
                setPadding(28, 16, 28, 16)
                layoutParams = LinearLayout.LayoutParams(-2, -2).apply { setMargins(6, 6, 6, 8) }
                setOnClickListener { mode = m; modeLbl.text = "\$lbl • \${(power*100).toInt()}%"; applyLiveVisuals() }
            })
        }
        fScroll.addView(fRow); bot.addView(fScroll)

        modeLbl = TextView(this).apply { text = "🛡 Anti-Glare • 65%"; setTextColor(Color.LTGRAY); textSize = 12f; gravity = Gravity.CENTER }
        pBar = SeekBar(this).apply {
            max = 100; progress = 65; setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(s: SeekBar?, p: Int, u: Boolean) { power = p / 100f; modeLbl.text = "Power: \$p%"; applyLiveVisuals() }
                override fun onStartTrackingTouch(s: SeekBar?) {}; override fun onStopTrackingTouch(s: SeekBar?) {}
            })
        }
        bot.addView(modeLbl); bot.addView(pBar)

        val shutterRow = LinearLayout(this).apply { gravity = Gravity.CENTER; setPadding(0, 14, 0, 0) }
        thumbView = ImageView(this).apply {
            scaleType = ImageView.ScaleType.CENTER_CROP
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Color.DKGRAY); setStroke(3, Color.WHITE) }
            layoutParams = LinearLayout.LayoutParams(120, 120)
            setOnClickListener { lastUri?.let { try { startActivity(Intent(Intent.ACTION_VIEW, it)) } catch (_: Exception) {} } }
        }
        val shutterBtn = View(this).apply {
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Color.WHITE); setStroke(10, Color.parseColor("#38BDF8")) }
            layoutParams = LinearLayout.LayoutParams(175, 175).apply { setMargins(70, 0, 70, 0) }
            setOnClickListener { triggerCapture() }
        }
        val resetBtn = TextView(this).apply {
            text = "1x"; textSize = 15f; setTextColor(Color.WHITE); gravity = Gravity.CENTER
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Color.parseColor("#33FFFFFF")) }
            layoutParams = LinearLayout.LayoutParams(120, 120)
            setOnClickListener { setZoom(1.0f) }
        }
        shutterRow.addView(thumbView); shutterRow.addView(shutterBtn); shutterRow.addView(resetBtn)
        bot.addView(shutterRow); root.addView(bot); setContentView(root)

        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) startCam()
        else ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.CAMERA), 101)
    }

    private fun setZoom(z: Float) {
        zoom = z; try { cam?.cameraControl?.setZoomRatio(z) } catch (_: Exception) {}
        zBadge.text = String.format("%.1fx", z)
        val d = if (maxZ - minZ > 0.01f) (maxZ - minZ) else 1f
        zBar.progress = (((z - minZ) / d) * 100).toInt().coerceIn(0, 100)
    }

    private fun applyLiveVisuals() {
        val c = cam ?: return
        try {
            val r = c.cameraInfo.exposureState.exposureCompensationRange
            c.cameraControl.setExposureCompensationIndex(when(mode) {
                "ANTI_GLARE" -> (r.lower * power * 0.80f).toInt()
                "NIGHT" -> (r.lower * power * 0.50f).toInt()
                "BEAUTY" -> (r.upper * power * 0.25f).toInt()
                else -> 0
            })
        } catch (_: Exception) {}

        val alpha = (power * 75).toInt().coerceIn(0, 90)
        filterTintOverlay.setBackgroundColor(when(mode) {
            "ANTI_GLARE" -> Color.argb(alpha, 10, 20, 35)
            "NIGHT" -> Color.argb(alpha, 255, 175, 40)
            "BEAUTY" -> Color.argb((alpha * 0.7f).toInt(), 255, 210, 200)
            else -> Color.TRANSPARENT
        })
    }

    override fun onRequestPermissionsResult(rc: Int, p: Array<out String>, gr: IntArray) {
        super.onRequestPermissionsResult(rc, p, gr)
        if (rc == 101 && gr.isNotEmpty() && gr[0] == PackageManager.PERMISSION_GRANTED) startCam()
    }

    private fun startCam() {
        val future = ProcessCameraProvider.getInstance(this)
        future.addListener({
            try {
                val cp = future.get()
                val preview = Preview.Builder().build().also { it.setSurfaceProvider(previewView.surfaceProvider) }
                imgCapture = ImageCapture.Builder().setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY).build()
                cp.unbindAll()
                cam = cp.bindToLifecycle(this, CameraSelector.Builder().requireLensFacing(lens).build(), preview, imgCapture)
                minZ = cam?.cameraInfo?.zoomState?.value?.minZoomRatio ?: 1.0f
                maxZ = cam?.cameraInfo?.zoomState?.value?.maxZoomRatio ?: 8.0f
                setZoom(1.0f); applyLiveVisuals()
            } catch (e: Exception) {
                Toast.makeText(this, "Camera Ready Error: \${e.message}", Toast.LENGTH_LONG).show()
            }
        }, ContextCompat.getMainExecutor(this))
    }

    private fun triggerCapture() {
        if (timerSec == 0) { capturePhoto(); return }
        var rem = timerSec; timerTxt.visibility = View.VISIBLE
        val h = Handler(Looper.getMainLooper())
        h.post(object : Runnable {
            override fun run() {
                if (rem > 0) { timerTxt.text = "\$rem"; rem--; h.postDelayed(this, 1000) }
                else { timerTxt.visibility = View.GONE; capturePhoto() }
            }
        })
    }

    private fun capturePhoto() {
        val cap = imgCapture ?: return
        Toast.makeText(this, "📸 Capturing AI HD Photo...", Toast.LENGTH_SHORT).show()
        val tmp = File(cacheDir, "snap.jpg")
        cap.takePicture(ImageCapture.OutputFileOptions.Builder(tmp).build(), exec, object : ImageCapture.OnImageSavedCallback {
            override fun onError(e: ImageCaptureException) { runOnUiThread { Toast.makeText(this@MainActivity, "Capture Failed: \${e.message}", Toast.LENGTH_SHORT).show() } }
            override fun onImageSaved(res: ImageCapture.OutputFileResults) {
                try {
                    val opts = BitmapFactory.Options().apply { inSampleSize = 2 }
                    var bmp = BitmapFactory.decodeFile(tmp.absolutePath, opts) ?: return
                    if (lens == CameraSelector.LENS_FACING_FRONT) {
                        val m = Matrix().apply { postScale(-1f, 1f) }
                        bmp = Bitmap.createBitmap(bmp, 0, 0, bmp.width, bmp.height, m, true)
                    }
                    val graded = applyGrade(bmp)
                    val finalBmp = if (aiPro) aiSharpen(graded) else graded

                    val fn = "AuraCam_\${System.currentTimeMillis()}.jpg"
                    val cv = ContentValues().apply {
                        put(MediaStore.Images.Media.DISPLAY_NAME, fn); put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
                        if (Build.VERSION.SDK_INT >= 29) put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/AuraCamAI")
                    }
                    contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, cv)?.let { uri ->
                        contentResolver.openOutputStream(uri)?.use { finalBmp.compress(Bitmap.CompressFormat.JPEG, 96, it) }
                        lastUri = uri
                        runOnUiThread { thumbView.setImageBitmap(finalBmp); Toast.makeText(this@MainActivity, "✨ Saved: \$fn", Toast.LENGTH_LONG).show() }
                    }
                } catch (ex: Exception) {
                    runOnUiThread { Toast.makeText(this@MainActivity, "Error: \${ex.message}", Toast.LENGTH_SHORT).show() }
                }
            }
        })
    }

    private fun applyGrade(src: Bitmap): Bitmap {
        val out = Bitmap.createBitmap(src.width, src.height, Bitmap.Config.ARGB_8888)
        val s = power
        val cm = when (mode) {
            "BEAUTY" -> ColorMatrix(floatArrayOf(1.08f,0.04f,0.02f,0f,24f*s, 0.03f,1.05f,0.02f,0f,22f*s, 0.02f,0.03f,1.03f,0f,20f*s, 0f,0f,0f,1f,0f))
            "NIGHT" -> { val c = 1.1f+0.35f*s; val b = -45f*s; ColorMatrix(floatArrayOf(c,0f,0f,0f,b, 0f,c*0.92f,0f,0f,b, 0f,0f,c*(1f-0.5f*s),0f,b, 0f,0f,0f,1f,0f)) }
            "VIVID" -> ColorMatrix(floatArrayOf(1.25f,0f,0f,0f,-12f, 0f,1.25f,0f,0f,-12f, 0f,0f,1.25f,0f,-12f, 0f,0f,0f,1f,0f))
            "BW" -> ColorMatrix().apply { setSaturation(0f) }
            "NATURAL" -> ColorMatrix(floatArrayOf(1.12f,0f,0f,0f,6f, 0f,1.12f,0f,0f,6f, 0f,0f,1.12f,0f,6f, 0f,0f,0f,1f,0f))
            else -> { val c = 1f+0.42f*s; val b = -55f*s; ColorMatrix(floatArrayOf(c,0f,0f,0f,b, 0f,c,0f,0f,b, 0f,0f,c*(1f-0.18f*s),0f,b, 0f,0f,0f,1f,0f)) }
        }
        Canvas(out).drawBitmap(src, 0f, 0f, Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply { colorFilter = ColorMatrixColorFilter(cm) })
        return out
    }

    private fun aiSharpen(src: Bitmap): Bitmap {
        val w = src.width; val h = src.height
        val px = IntArray(w * h); src.getPixels(px, 0, w, 0, 0, w, h)
        val out = px.copyOf()
        val amt = if (zoom > 1.2f) 0.85f else 0.50f
        for (y in 1 until h - 1) for (x in 1 until w - 1) {
            val i = y * w + x; val c = px[i]; val t = px[i - w]; val b = px[i + w]; val l = px[i - 1]; val r = px[i + 1]
            out[i] = Color.rgb(
                (Color.red(c)*(1+4*amt)-amt*(Color.red(t)+Color.red(b)+Color.red(l)+Color.red(r))).toInt().coerceIn(0,255),
                (Color.green(c)*(1+4*amt)-amt*(Color.green(t)+Color.green(b)+Color.green(l)+Color.green(r))).toInt().coerceIn(0,255),
                (Color.blue(c)*(1+4*amt)-amt*(Color.blue(t)+Color.blue(b)+Color.blue(l)+Color.blue(r))).toInt().coerceIn(0,255)
            )
        }
        return Bitmap.createBitmap(out, w, h, Bitmap.Config.ARGB_8888)
    }

    override fun onDestroy() { super.onDestroy(); exec.shutdown() }
}
EOF

sed -i 's/<application/<uses-permission android:name="android.permission.CAMERA" \/>\n    <application/' AntiReflectionV6/app/src/main/AndroidManifest.xml
sed -i 's/android:icon="[^"]*"/android:icon="@drawable\/auracam_logo"/g; s/android:roundIcon="[^"]*"/android:roundIcon="@drawable\/auracam_logo"/g; s/android:label="[^"]*"/android:label="AuraCam AI"/g' AntiReflectionV6/app/src/main/AndroidManifest.xml
printf "\nandroid { compileOptions { sourceCompatibility JavaVersion.VERSION_17; targetCompatibility JavaVersion.VERSION_17 }; kotlinOptions { jvmTarget = '17' } }\ndependencies { implementation 'androidx.camera:camera-core:1.3.4'; implementation 'androidx.camera:camera-camera2:1.3.4'; implementation 'androidx.camera:camera-lifecycle:1.3.4'; implementation 'androidx.camera:camera-view:1.3.4' }\n" >> AntiReflectionV6/app/build.gradle
