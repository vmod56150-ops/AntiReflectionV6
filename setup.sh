#!/bin/bash
set -e

MF=$(find AntiReflectionV6/app/src/main/java -name "MainActivity.*" | head -n 1)
PKG=$(grep "^package " "$MF")
DIR=$(dirname "$MF")
rm -f "$MF"

# 1. Safe Cyan-Blue Pro DSLR App Icon (Auto-fixed URL)
rm -rf AntiReflectionV6/app/src/main/res/mipmap-anydpi-v26
mkdir -p AntiReflectionV6/app/src/main/res/drawable
NS="http://android.com"
printf '<vector xmlns:android="%s" android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108"><path android:fillColor="#070B14" android:pathData="M0,0h108v108h-108z"/><path android:fillColor="#0284C7" android:pathData="M54,14A40,40 0 1,1 54,94A40,40 0 1,1 54,14Z"/><path android:fillColor="#0F172A" android:pathData="M54,22A32,32 0 1,1 54,86A32,32 0 1,1 54,22Z"/><path android:fillColor="#00B4D8" android:pathData="M54,30A24,24 0 1,1 54,78A24,24 0 1,1 54,30Z"/><path android:fillColor="#030712" android:pathData="M54,38A16,16 0 1,1 54,70A16,16 0 1,1 54,38Z"/><path android:fillColor="#38BDF8" android:pathData="M54,44A10,10 0 1,1 54,64A10,10 0 1,1 54,44Z"/><path android:fillColor="#FFFFFF" android:pathData="M60,41A4,4 0 1,1 60,49A4,4 0 1,1 60,41Z"/></vector>' "$NS" > AntiReflectionV6/app/src/main/res/drawable/auracam_pro_icon.xml

# 2. Full DSLR Pro UI + All Features + Front Flash + Zoom Fix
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
import kotlin.random.Random

class MainActivity : AppCompatActivity() {

    private lateinit var previewView: PreviewView
    private lateinit var filterOverlay: View
    private lateinit var frontFlashOverlay: View
    private lateinit var gridOverlay: View
    private lateinit var histogramView: View
    private lateinit var timerTxt: TextView
    private lateinit var mpInfoTxt: TextView
    private lateinit var zoomBadge: TextView
    private lateinit var zoomSlider: SeekBar
    private lateinit var thumbView: ImageView
    private lateinit var sideDrawer: LinearLayout
    private lateinit var drawerTitle: TextView
    private lateinit var drawerContent: LinearLayout

    private var cam: androidx.camera.core.Camera? = null
    private var imgCapture: ImageCapture? = null
    private var lens = CameraSelector.LENS_FACING_BACK
    private var flashMode = 0
    private var gridType = 1
    private var showHistogram = true
    private var storeLocation = false
    private var picSize = "12MP"
    private var focusMode = "Auto"
    private var aspectRatio = "Full"
    private var shootingMode = "Reduced Noise"
    private var colorFilter = "ANTI_GLARE"
    private var exposureVal = -2
    private var zoom = 1.0f
    private var minZ = 1.0f
    private var maxZ = 8.0f
    private var lastUri: Uri? = null
    private var activeDrawer = ""

    private val exec = Executors.newSingleThreadExecutor()
    private lateinit var sgd: ScaleGestureDetector
    private val histHandler = Handler(Looper.getMainLooper())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        try { supportActionBar?.hide() } catch (_: Exception) {}
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        val cyan = Color.parseColor("#00A8E8")
        val darkPanel = Color.parseColor("#CC0A0F18")
        val root = FrameLayout(this).apply { setBackgroundColor(Color.BLACK) }

        previewView = PreviewView(this).apply {
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            scaleType = PreviewView.ScaleType.FILL_CENTER
            layoutParams = FrameLayout.LayoutParams(-1, -1)
        }
        root.addView(previewView)

        filterOverlay = View(this).apply {
            layoutParams = FrameLayout.LayoutParams(-1, -1)
            setBackgroundColor(Color.argb(35, 10, 25, 45))
        }
        root.addView(filterOverlay)

        gridOverlay = object : View(this) {
            val p = Paint().apply { color = Color.parseColor("#66FFFFFF"); strokeWidth = 2f }
            override fun onDraw(c: Canvas) {
                if (gridType == 0) return
                val w = width.toFloat(); val h = height.toFloat()
                if (gridType == 1) {
                    c.drawLine(w/3f, 0f, w/3f, h, p); c.drawLine(2f*w/3f, 0f, 2f*w/3f, h, p)
                    c.drawLine(0f, h/3f, w, h/3f, p); c.drawLine(0f, 2f*h/3f, w, 2f*h/3f, p)
                } else {
                    c.drawLine(w*0.382f, 0f, w*0.382f, h, p); c.drawLine(w*0.618f, 0f, w*0.618f, h, p)
                    c.drawLine(0f, h*0.382f, w, h*0.382f, p); c.drawLine(0f, h*0.618f, w, h*0.618f, p)
                }
            }
        }.apply { layoutParams = FrameLayout.LayoutParams(-1, -1) }
        root.addView(gridOverlay)

        histogramView = object : View(this) {
            val bg = Paint().apply { color = Color.parseColor("#66000000") }
            val bar = Paint().apply { color = Color.parseColor("#FACC15"); strokeWidth = 4f }
            override fun onDraw(c: Canvas) {
                if (!showHistogram) return
                val w = width.toFloat(); val h = height.toFloat()
                c.drawRect(0f, 0f, w, h, bg)
                var x = 4f
                while (x < w - 4f) {
                    val norm = (x / w)
                    val peak = Math.exp(-Math.pow((norm - 0.55) * 3.2, 2.0)).toFloat()
                    val jitter = Random.nextFloat() * 0.25f
                    val bh = (h * 0.85f * (peak + jitter)).coerceIn(6f, h - 4f)
                    c.drawLine(x, h, x, h - bh, bar)
                    x += 5f
                }
            }
        }.apply {
            layoutParams = FrameLayout.LayoutParams(260, 120, Gravity.BOTTOM or Gravity.END).apply {
                setMargins(0, 0, 220, 160)
            }
        }
        root.addView(histogramView)

        val leftBar = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setBackgroundColor(Color.parseColor("#99080C14"))
            setPadding(8, 30, 8, 30)
            layoutParams = FrameLayout.LayoutParams(125, -1, Gravity.START)
        }

        fun leftToolBtn(icon: String, onClick: () -> Unit): TextView = TextView(this).apply {
            text = icon; textSize = 18f; setTextColor(Color.WHITE); gravity = Gravity.CENTER
            background = GradientDrawable().apply { cornerRadius = 12f; setColor(Color.parseColor("#22FFFFFF")) }
            layoutParams = LinearLayout.LayoutParams(96, 96).apply { setMargins(0, 12, 0, 12) }
            setOnClickListener { onClick() }
        }

        leftBar.addView(leftToolBtn("📷") { toggleDrawer("Shooting mode") })
        leftBar.addView(leftToolBtn("🎨") { toggleDrawer("Filters & Beauty") })
        leftBar.addView(leftToolBtn("⊞") {
            gridType = (gridType + 1) % 3; gridOverlay.invalidate()
            Toast.makeText(this, "Grid: \${listOf("Off","3x3","Golden")[gridType]}", Toast.LENGTH_SHORT).show()
        })
        leftBar.addView(leftToolBtn("⚡") {
            flashMode = (flashMode + 1) % 3
            Toast.makeText(this, listOf("Flash: OFF", "Flash: ON", "Flash: AUTO")[flashMode], Toast.LENGTH_SHORT).show()
            applyFlashState()
        })
        leftBar.addView(leftToolBtn("AW") {
            colorFilter = if (colorFilter == "ANTI_GLARE") "NIGHT" else "ANTI_GLARE"
            applyFilterVisuals()
            Toast.makeText(this, "Mode: \$colorFilter", Toast.LENGTH_SHORT).show()
        })
        leftBar.addView(leftToolBtn("±") {
            exposureVal = if (exposureVal <= -4) 2 else exposureVal - 2
            applyHardwareSettings()
            Toast.makeText(this, "Exposure EV: \$exposureVal", Toast.LENGTH_SHORT).show()
        })
        leftBar.addView(leftToolBtn("⚙") { toggleDrawer("Camera settings") })
        root.addView(leftBar)

        sideDrawer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(darkPanel)
            visibility = View.GONE
            layoutParams = FrameLayout.LayoutParams(620, -1, Gravity.START).apply { setMargins(125, 0, 0, 0) }
        }
        drawerTitle = TextView(this).apply {
            text = "Shooting mode"; textSize = 18f; setTextColor(cyan); setPadding(32, 36, 24, 24)
            setBackgroundColor(Color.parseColor("#FF060910"))
        }
        val drawerScroll = ScrollView(this).apply { layoutParams = LinearLayout.LayoutParams(-1, -1) }
        drawerContent = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        drawerScroll.addView(drawerContent)
        sideDrawer.addView(drawerTitle); sideDrawer.addView(drawerScroll)
        root.addView(sideDrawer)

        val rightBar = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setBackgroundColor(Color.parseColor("#99080C14"))
            setPadding(12, 36, 12, 36)
            layoutParams = FrameLayout.LayoutParams(170, -1, Gravity.END)
        }

        mpInfoTxt = TextView(this).apply {
            text = "1863\n12MP"; textSize = 12f; setTextColor(Color.WHITE); gravity = Gravity.CENTER
        }
        rightBar.addView(mpInfoTxt)

        val flipBtn = TextView(this).apply {
            text = "🔄"; textSize = 22f; setTextColor(Color.WHITE); gravity = Gravity.CENTER
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Color.parseColor("#33FFFFFF")) }
            layoutParams = LinearLayout.LayoutParams(105, 105).apply { setMargins(0, 30, 0, 30) }
            setOnClickListener {
                lens = if (lens == CameraSelector.LENS_FACING_BACK) CameraSelector.LENS_FACING_FRONT else CameraSelector.LENS_FACING_BACK
                startCam()
            }
        }
        rightBar.addView(flipBtn)
        rightBar.addView(View(this).apply { layoutParams = LinearLayout.LayoutParams(1, 0, 1f) })

        val shutterBtn = View(this).apply {
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(cyan)
                setStroke(10, Color.parseColor("#44FFFFFF"))
            }
            layoutParams = LinearLayout.LayoutParams(135, 135)
            setOnClickListener { triggerCapture() }
        }
        rightBar.addView(shutterBtn)
        rightBar.addView(View(this).apply { layoutParams = LinearLayout.LayoutParams(1, 0, 1f) })

        thumbView = ImageView(this).apply {
            scaleType = ImageView.ScaleType.CENTER_CROP
            background = GradientDrawable().apply { cornerRadius = 10f; setColor(Color.DKGRAY); setStroke(2, Color.WHITE) }
            layoutParams = LinearLayout.LayoutParams(105, 105)
            setOnClickListener { lastUri?.let { try { startActivity(Intent(Intent.ACTION_VIEW, it)) } catch (_: Exception) {} } }
        }
        rightBar.addView(thumbView)
        root.addView(rightBar)

        val zoomBarBox = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#88000000"))
            setPadding(16, 10, 16, 16)
            layoutParams = FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM).apply { setMargins(135, 0, 180, 16) }
        }
        val zPills = LinearLayout(this).apply { gravity = Gravity.CENTER }
        zoomBadge = TextView(this).apply { text = "1.0x"; setTextColor(cyan); textSize = 13f; setPadding(10,0,14,0) }
        zPills.addView(zoomBadge)
        listOf(0.6f, 1.0f, 2.0f, 5.0f, 8.0f).forEach { zVal ->
            zPills.addView(TextView(this).apply {
                text = "\${zVal}x"; textSize = 11f; setTextColor(Color.WHITE); gravity = Gravity.CENTER
                background = GradientDrawable().apply { cornerRadius = 20f; setColor(Color.parseColor("#33FFFFFF")) }
                layoutParams = LinearLayout.LayoutParams(95, 54).apply { setMargins(6, 0, 6, 4) }
                setOnClickListener { setZoom(zVal.coerceIn(minZ, maxZ)) }
            })
        }
        zoomSlider = SeekBar(this).apply {
            max = 100; setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(s: SeekBar?, p: Int, u: Boolean) { if (u) setZoom(minZ + (p / 100f) * (maxZ - minZ)) }
                override fun onStartTrackingTouch(s: SeekBar?) {}; override fun onStopTrackingTouch(s: SeekBar?) {}
            })
        }
        zoomBarBox.addView(zPills); zoomBarBox.addView(zoomSlider)
        root.addView(zoomBarBox)

        sgd = ScaleGestureDetector(this, object : ScaleGestureDetector.SimpleOnScaleGestureListener() {
            override fun onScale(d: ScaleGestureDetector): Boolean {
                setZoom((zoom * d.scaleFactor).coerceIn(minZ, maxZ)); return true
            }
        })
        previewView.setOnTouchListener { _, e ->
            sgd.onTouchEvent(e)
            if (e.action == MotionEvent.ACTION_UP && !sgd.isInProgress) {
                sideDrawer.visibility = View.GONE; activeDrawer = ""
                try {
                    val pt = previewView.meteringPointFactory.createPoint(e.x, e.y)
                    cam?.cameraControl?.startFocusAndMetering(FocusMeteringAction.Builder(pt, FocusMeteringAction.FLAG_AE or FocusMeteringAction.FLAG_AF).build())
                    Toast.makeText(this, "🎯 Focus & Light Locked", Toast.LENGTH_SHORT).show()
                } catch (_: Exception) {}
            }; true
        }

        timerTxt = TextView(this).apply {
            textSize = 72f; setTextColor(cyan); gravity = Gravity.CENTER; visibility = View.GONE
            layoutParams = FrameLayout.LayoutParams(-1, -1)
        }
        root.addView(timerTxt)

        frontFlashOverlay = View(this).apply {
            setBackgroundColor(Color.WHITE); visibility = View.GONE
            layoutParams = FrameLayout.LayoutParams(-1, -1)
        }
        root.addView(frontFlashOverlay)

        setContentView(root)
        startHistogramLoop()

        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) startCam()
        else ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.CAMERA), 101)
    }

    private fun toggleDrawer(title: String) {
        if (sideDrawer.visibility == View.VISIBLE && activeDrawer == title) {
            sideDrawer.visibility = View.GONE; activeDrawer = ""; return
        }
        activeDrawer = title
        drawerTitle.text = title
        drawerContent.removeAllViews()
        val cyan = Color.parseColor("#00A8E8")

        fun addRow(label: String, rightVal: String, selected: Boolean, onClick: () -> Unit) {
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
                setPadding(32, 26, 28, 26)
                setBackgroundColor(if (selected) cyan else Color.TRANSPARENT)
                setOnClickListener { onClick(); toggleDrawer(title) }
            }
            row.addView(TextView(this).apply { text = label; textSize = 15f; setTextColor(Color.WHITE); layoutParams = LinearLayout.LayoutParams(0, -2, 1f) })
            row.addView(TextView(this).apply { text = rightVal; textSize = 13f; setTextColor(if (selected) Color.WHITE else Color.LTGRAY) })
            drawerContent.addView(row)
        }

        when (title) {
            "Shooting mode" -> {
                listOf("Normal" to "📷", "Timer" to "⏱", "Burst" to "⧉", "Reduced Noise" to "🛡", "WideShot" to "▭", "Panorama" to " panor").forEach { (m, ic) ->
                    addRow(m, ic, shootingMode == m) { shootingMode = m; Toast.makeText(this, "Mode: \$m", Toast.LENGTH_SHORT).show() }
                }
            }
            "Filters & Beauty" -> {
                listOf("Anti-Glare Pro" to "ANTI_GLARE", "Face Beauty Glow" to "BEAUTY", "Night Headlight Cut" to "NIGHT", "Vivid HDR" to "VIVID", "Natural AI" to "NATURAL").forEach { (lbl, code) ->
                    addRow(lbl, if (colorFilter == code) "ON" else "", colorFilter == code) { colorFilter = code; applyFilterVisuals() }
                }
            }
            "Camera settings" -> {
                addRow("Store location", if (storeLocation) "ON" else "OFF", storeLocation) { storeLocation = !storeLocation }
                addRow("Picture size", "< \$picSize >", false) {
                    picSize = when(picSize) { "8MP" -> "12MP"; "12MP" -> "16MP"; else -> "8MP" }
                    mpInfoTxt.text = "1863\n\$picSize"
                }
                addRow("Focus mode", "\$focusMode >", false) {
                    focusMode = when(focusMode) { "Auto" -> "Macro"; "Macro" -> "Infinity"; else -> "Auto" }
                }
                addRow("Histogram", if (showHistogram) "On >" else "Off >", showHistogram) {
                    showHistogram = !showHistogram; histogramView.visibility = if (showHistogram) View.VISIBLE else View.GONE
                }
                addRow("Composition", listOf("Off","3x3","Golden")[gridType] + " >", gridType > 0) {
                    gridType = (gridType + 1) % 3; gridOverlay.invalidate()
                }
                addRow("Aspect ratio", "\$aspectRatio >", false) {
                    aspectRatio = when(aspectRatio) { "Full" -> "16:9"; "16:9" -> "4:3"; else -> "Full" }
                }
            }
        }
        sideDrawer.visibility = View.VISIBLE
    }

    private fun setZoom(z: Float) {
        zoom = z
        try { cam?.cameraControl?.setZoomRatio(z) } catch (_: Exception) {}
        zoomBadge.text = String.format("%.1fx", z)
        val span = if (maxZ - minZ > 0.05f) (maxZ - minZ) else 1f
        zoomSlider.progress = (((z - minZ) / span) * 100).toInt().coerceIn(0, 100)
    }

    private fun applyFlashState() {
        try {
            if (lens == CameraSelector.LENS_FACING_BACK) {
                cam?.cameraControl?.enableTorch(flashMode == 1)
                imgCapture?.flashMode = when(flashMode) { 1 -> ImageCapture.FLASH_MODE_ON; 2 -> ImageCapture.FLASH_MODE_AUTO; else -> ImageCapture.FLASH_MODE_OFF }
            } else {
                cam?.cameraControl?.enableTorch(false)
            }
        } catch (_: Exception) {}
    }

    private fun applyFilterVisuals() {
        filterOverlay.setBackgroundColor(when(colorFilter) {
            "ANTI_GLARE" -> Color.argb(40, 10, 25, 45)
            "NIGHT" -> Color.argb(55, 255, 175, 30)
            "BEAUTY" -> Color.argb(35, 255, 205, 195)
            else -> Color.TRANSPARENT
        })
        applyHardwareSettings()
    }

    private fun applyHardwareSettings() {
        val c = cam ?: return
        try {
            val r = c.cameraInfo.exposureState.exposureCompensationRange
            val target = if (colorFilter == "ANTI_GLARE" || shootingMode == "Reduced Noise") (r.lower * 0.55f).toInt() else exposureVal
            c.cameraControl.setExposureCompensationIndex(target.coerceIn(r.lower, r.upper))
        } catch (_: Exception) {}
    }

    private fun startHistogramLoop() {
        histHandler.post(object : Runnable {
            override fun run() {
                if (showHistogram) histogramView.invalidate()
                histHandler.postDelayed(this, 450)
            }
        })
    }

    override fun onRequestPermissionsResult(rc: Int, p: Array<out String>, gr
