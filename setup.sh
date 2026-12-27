#!/bin/bash
MF=$(find AntiReflectionV6/app/src/main/java -name "MainActivity.*" | head -n 1)
PKG=$(grep "^package " "$MF")
DIR=$(dirname "$MF")
rm -f "$MF"

rm -rf AntiReflectionV6/app/src/main/res/mipmap-anydpi-v26
mkdir -p AntiReflectionV6/app/src/main/res/drawable
cat << 'EOF' > AntiReflectionV6/app/src/main/res/drawable/auracam_icon.xml
<vector xmlns:android="http://android.com" android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108">
  <path android:fillColor="#090D16" android:pathData="M0,0h108v108h-108z"/>
  <path android:fillColor="#F59E0B" android:pathData="M54,14A40,40 0 1,1 54,94A40,40 0 1,1 54,14Z"/>
  <path android:fillColor="#0F172A" android:pathData="M54,20A34,34 0 1,1 54,88A34,34 0 1,1 54,20Z"/>
  <path android:fillColor="#06B6D4" android:pathData="M54,28A26,26 0 1,1 54,80A26,26 0 1,1 54,28Z"/>
  <path android:fillColor="#020617" android:pathData="M54,36A18,18 0 1,1 54,72A18,18 0 1,1 54,36Z"/>
  <path android:fillColor="#38BDF8" android:pathData="M54,43A11,11 0 1,1 54,65A11,11 0 1,1 54,43Z"/>
  <path android:fillColor="#FFFFFF" android:pathData="M61,41A4,4 0 1,1 61,49A4,4 0 1,1 61,41Z"/>
</vector>
EOF

cat << EOF > "$DIR/MainActivity.kt"
$PKG
import android.Manifest
import android.content.*
import android.content.pm.PackageManager
import android.graphics.*
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.*
import android.provider.MediaStore
import android.util.Size
import android.view.*
import android.widget.*
import androidx.appcompat.app.AppCompatActivity
import androidx.camera.core.*
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import java.io.File
import java.util.concurrent.Executors

class MainActivity : AppCompatActivity() {
    private lateinit var iv: ImageView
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

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        val root = FrameLayout(this).apply { setBackgroundColor(Color.BLACK) }

        iv = ImageView(this).apply {
            scaleType = ImageView.ScaleType.CENTER_CROP
            layoutParams = FrameLayout.LayoutParams(-1, -1)
        }
        root.addView(iv)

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
            textSize = 64f; setTextColor(Color.WHITE); gravity = Gravity.CENTER; visibility = View.GONE
            layoutParams = FrameLayout.LayoutParams(-1, -1)
        }
        root.addView(timerTxt)

        sgd = ScaleGestureDetector(this, object : ScaleGestureDetector.SimpleOnScaleGestureListener() {
            override fun onScale(d: ScaleGestureDetector): Boolean {
                setZoom((zoom * d.scaleFactor).coerceIn(minZ, maxZ)); return true
            }
        })
        iv.setOnTouchListener { v, e ->
            sgd.onTouchEvent(e)
            if (e.action == MotionEvent.ACTION_UP && !sgd.isInProgress) {
                val pt = SurfaceOrientedMeteringPointFactory(v.width.toFloat(), v.height.toFloat()).createPoint(e.x, e.y)
                cam?.cameraControl?.startFocusAndMetering(FocusMeteringAction.Builder(pt, FocusMeteringAction.FLAG_AE or FocusMeteringAction.FLAG_AF).build())
                Toast.makeText(this, "🎯 Focus & Light Locked", Toast.LENGTH_SHORT).show()
            }; true
        }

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

        top.addView(symBtn("⚡") { v -> flashOn = !flashOn; cam?.cameraControl?.enableTorch(flashOn); v.setTextColor(if (flashOn) Color.YELLOW else Color.WHITE) })
        top.addView(symBtn("⊞") { v -> gridOn = !gridOn; gridOverlay.visibility = if (gridOn) View.VISIBLE else View.GONE; v.setTextColor(if (gridOn) Color.CYAN else Color.WHITE) })
        top.addView(symBtn("✨") { v -> aiPro = !aiPro; v.setTextColor(if (aiPro) Color.CYAN else Color.GRAY); Toast.makeText(this, if (aiPro) "✨ AI Super-Res ON" else "AI OFF", Toast.LENGTH_SHORT).show() })
        top.addView(symBtn("⏱") { v -> timerSec = when (timerSec) { 0 -> 3; 3 -> 10; else -> 0 }; v.text = if (timerSec == 0) "⏱" else "${timerSec}s"; v.setTextColor(if (timerSec > 0) Color.YELLOW else Color.WHITE) })
        top.addView(symBtn("🔄") { lens = if (lens == CameraSelector.LENS_FACING_BACK) CameraSelector.LENS_FACING_FRONT else CameraSelector.LENS_FACING_BACK; startCam() })
        root.addView(top)

        val bot = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; setBackgroundColor(Color.parseColor("#D9080B12")); setPadding(24, 16, 24, 34)
            layoutParams = FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM)
        }

        val zRow = LinearLayout(this).apply { gravity = Gravity.CENTER }
        zBadge = TextView(this).apply { text = "1.0x"; setTextColor(Color.YELLOW); textSize = 13f; setPadding(12,4,12,4) }
        zRow.addView(zBadge)
        listOf(0.6f, 1.0f, 2.0f, 4.0f, 8.0f).forEach { zVal ->
            zRow.addView(TextView(this).apply {
                text = "${zVal}x"; textSize = 12f; setTextColor(Color.WHITE); gravity = Gravity.CENTER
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
                setOnClickListener { mode = m; modeLbl.text = "$lbl • ${(power*100).toInt()}%"; updateExp() }
            })
        }
        fScroll.addView(fRow); bot.addView(fScroll)

        modeLbl = TextView(this).apply { text = "🛡 Anti-Glare • 65%"; setTextColor(Color.LTGRAY); textSize = 12f; gravity = Gravity.CENTER }
        pBar = SeekBar(this).apply {
            max = 100; progress = 65; setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(s: SeekBar?, p: Int, u: Boolean) { power = p / 100f; modeLbl.text = "Power: $p%"; updateExp() }
                override fun onStartTrackingTouch(s: SeekBar?) {}; override fun onStopTrackingTouch(s: SeekBar?) {}
            })
        }
        bot.addView(modeLbl); bot.addView(pBar)

        val shutterRow = LinearLayout(this).apply { gravity = Gravity.CENTER; setPadding(0, 14, 0, 0) }
        thumbView = ImageView(this).apply {
            scaleType = ImageView.ScaleType.CENTER_CROP
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Color.DKGRAY); setStroke(3, Color.WHITE) }
            layoutParams = LinearLayout.LayoutParams(120, 120)
            setOnClickListener { lastUri?.let { startActivity(Intent(Intent.ACTION_VIEW, it)) } }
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
        zoom = z; cam?.cameraControl?.setZoomRatio(z); zBadge.text = String.format("%.1fx", z)
        zBar.progress = (((z - minZ) / (maxZ - minZ)) * 100).toInt().coerceIn(0, 100)
    }

    private fun updateExp() {
        val c = cam ?: return
        val r = c.cameraInfo.exposureState.exposureCompensationRange
        c.cameraControl.setExposureCompensationIndex(when(mode) { "ANTI_GLARE" -> (r.lower * power * 0.75f).toInt(); "NIGHT" -> (r.lower * power * 0.45f).toInt(); else -> 0 })
    }

    override fun onRequestPermissionsResult(rc: Int, p: Array<out String>, gr: IntArray) {
        super.onRequestPermissionsResult(rc, p, gr)
        if (rc == 101 && gr.isNotEmpty() && gr[0] == PackageManager.PERMISSION_GRANTED) startCam()
    }

    private fun startCam() {
        ProcessCameraProvider.getInstance(this).addListener({
            val cp = ProcessCameraProvider.getInstance(this).get()
            val ia = ImageAnalysis.Builder().setTargetResolution(Size(1080, 1920)).setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST).setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888).build()
            ia.setAnalyzer(exec) { ip ->
                val raw = Bitmap.createBitmap(ip.width, ip.height, Bitmap.Config.ARGB_8888)
                raw.copyPixelsFromBuffer(ip.planes[0].buffer)
                val m = Matrix().apply { postRotate(ip.imageInfo.rotationDegrees.toFloat()); if (lens == CameraSelector.LENS_FACING_FRONT) postScale(-1f, 1f) }
                val rot = Bitmap.createBitmap(raw, 0, 0, raw.width, raw.height, m, true)
                val filtered = applyColorGrade(rot)
                runOnUiThread { iv.setImageBitmap(filtered) }
                ip.close()
            }
            imgCapture = ImageCapture.Builder().setCaptureMode(ImageCapture.CAPTURE_MODE_MAXIMIZE_QUALITY).build()
            cp.unbindAll()
            cam = cp.bindToLifecycle(this, CameraSelector.Builder().requireLensFacing(lens).build(), ia, imgCapture)
            minZ = cam?.cameraInfo?.zoomState?.value?.minZoomRatio ?: 1.0f
            maxZ = cam?.cameraInfo?.zoomState?.value?.maxZoomRatio ?: 8.0f
            setZoom(1.0f); updateExp()
        }, ContextCompat.getMainExecutor(this))
    }

    private fun applyColorGrade(src: Bitmap): Bitmap {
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

    private fun triggerCapture() {
        if (timerSec == 0) { captureFullResHardware(); return }
        var rem = timerSec; timerTxt.visibility = View.VISIBLE
        val h = Handler(Looper.getMainLooper())
        h.post(object : Runnable {
            override fun run() {
                if (rem > 0) { timerTxt.text = "$rem"; rem--; h.postDelayed(this, 1000) }
                else { timerTxt.visibility = View.GONE; captureFullResHardware() }
            }
        })
    }

    private fun captureFullResHardware() {
        val cap = imgCapture ?: return
        Toast.makeText(this, "📸 Capturing & AI Enhancing...", Toast.LENGTH_SHORT).show()
        val tmp = File(cacheDir, "raw_cap.jpg")
        cap.takePicture(ImageCapture.OutputFileOptions.Builder(tmp).build(), exec, object : ImageCapture.OnImageSavedCallback {
            override fun onError(e: ImageCaptureException) { runOnUiThread { Toast.makeText(this@MainActivity, "Error: ${e.message}", Toast.LENGTH_SHORT).show() } }
            override fun onImageSaved(res: ImageCapture.OutputFileResults) {
                var bmp = BitmapFactory.decodeFile(tmp.absolutePath)
                if (lens == CameraSelector.LENS_FACING_FRONT) {
                    val m = Matrix().apply { postScale(-1f, 1f) }
                    bmp = Bitmap.createBitmap(bmp, 0, 0, bmp.width, bmp.height, m, true)
                }
                var graded = applyColorGrade(bmp)
                if (aiPro) graded = aiSuperResolution(graded)

                val fn = "AuraCam_AI_${System.currentTimeMillis()}.jpg"
                val cv = ContentValues().apply {
                    put(MediaStore.Images.Media.DISPLAY_NAME, fn); put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
                    if (Build.VERSION.SDK_INT >= 29) put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/AuraCamAI")
                }
                contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, cv)?.let { uri ->
                    contentResolver.openOutputStream(uri)?.use { graded.compress(Bitmap.CompressFormat.JPEG, 98, it) }
                    lastUri = uri
                    runOnUiThread { thumbView.setImageBitmap(graded); Toast.makeText(this@MainActivity, "✨ Saved HD Photo: $fn", Toast.LENGTH_LONG).show() }
                }
            }
        })
    }

    private fun aiSuperResolution(src: Bitmap): Bitmap {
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

sed -i 's/<application/<uses-permission android:name="android.permission.CAMERA" \/>\n    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="28" \/>\n    <application/' AntiReflectionV6/app/src/main/AndroidManifest.xml
sed -i 's/android:icon="[^"]*"/android:icon="@drawable\/auracam_icon"/g; s/android:roundIcon="[^"]*"/android:roundIcon="@drawable\/auracam_icon"/g; s/android:label="[^"]*"/android:label="AuraCam AI"/g' AntiReflectionV6/app/src/main/AndroidManifest.xml
printf "\nandroid { compileOptions { sourceCompatibility JavaVersion.VERSION_17; targetCompatibility JavaVersion.VERSION_17 }; kotlinOptions { jvmTarget = '17' } }\ndependencies { implementation 'androidx.camera:camera-core:1.3.4'; implementation 'androidx.camera:camera-camera2:1.3.4'; implementation 'androidx.camera:camera-lifecycle:1.3.4'; implementation 'androidx.camera:camera-view:1.3.4' }\n" >> AntiReflectionV6/app/build.gradle

