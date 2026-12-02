package com.rahcreatives.jj.support

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.Base64
import android.util.Log
import androidx.exifinterface.media.ExifInterface
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import java.io.ByteArrayOutputStream
import kotlin.math.max

/**
 * Picks one picture from the phone for "Lampirkan tangkapan layar" on the
 * Kirim Masukan page. Uses Android's photo picker (Android 13+) or the
 * system file chooser: neither needs a storage permission. The picture is
 * turned upright, shrunk so its longer side is at most maxSide pixels and
 * returned as a JPEG.
 *
 * GDScript side (res://src/support/image_picker.gd):
 *   var p = Engine.get_singleton("JJImagePicker")
 *   p.pick(1280, 80)   -> image_picked(base64_jpeg) / image_cancelled() / image_failed(detail)
 */
class JJImagePicker(godot: Godot) : GodotPlugin(godot) {

    private var maxSide = 1280
    private var quality = 80

    override fun getPluginName(): String = "JJImagePicker"

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo("image_picked", String::class.java),
        SignalInfo("image_cancelled"),
        SignalInfo("image_failed", String::class.java),
    )

    @UsedByGodot
    fun pick(p_maxSide: Int, p_quality: Int) {
        val act = activity
        if (act == null) {
            emit("image_failed", "no activity")
            return
        }
        maxSide = p_maxSide.coerceIn(256, 4096)
        quality = p_quality.coerceIn(30, 100)
        val intent = if (Build.VERSION.SDK_INT >= 33) {
            Intent(MediaStore.ACTION_PICK_IMAGES).setType("image/*")
        } else {
            Intent(Intent.ACTION_GET_CONTENT).setType("image/*").addCategory(Intent.CATEGORY_OPENABLE)
        }
        act.runOnUiThread {
            try {
                act.startActivityForResult(intent, REQUEST)
            } catch (e: Exception) {
                Log.w(TAG, "no picker", e)
                emit("image_failed", "no picker: ${e.message}")
            }
        }
    }

    override fun onMainActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onMainActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST) return
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            emit("image_cancelled")
            return
        }
        // Decoding a photo can take a moment; keep it off the UI thread.
        Thread {
            try {
                emit("image_picked", Base64.encodeToString(load(uri), Base64.NO_WRAP))
            } catch (e: Exception) {
                Log.w(TAG, "could not read $uri", e)
                emit("image_failed", e.message ?: "unreadable picture")
            }
        }.start()
    }

    private fun load(uri: Uri): ByteArray {
        val resolver = activity!!.contentResolver
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        resolver.openInputStream(uri).use { BitmapFactory.decodeStream(it, null, bounds) }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) error("not a picture")
        var sample = 1
        while (max(bounds.outWidth, bounds.outHeight) / (sample * 2) >= maxSide) sample *= 2
        val opts = BitmapFactory.Options().apply { inSampleSize = sample }
        var bitmap = resolver.openInputStream(uri).use { BitmapFactory.decodeStream(it, null, opts) }
            ?: error("could not decode")
        val rotation = resolver.openInputStream(uri).use {
            if (it == null) 0 else when (ExifInterface(it).getAttributeInt(
                ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)) {
                ExifInterface.ORIENTATION_ROTATE_90 -> 90
                ExifInterface.ORIENTATION_ROTATE_180 -> 180
                ExifInterface.ORIENTATION_ROTATE_270 -> 270
                else -> 0
            }
        }
        val scale = minOf(1f, maxSide.toFloat() / max(bitmap.width, bitmap.height))
        if (scale < 1f || rotation != 0) {
            val m = Matrix().apply {
                postScale(scale, scale)
                postRotate(rotation.toFloat())
            }
            bitmap = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, m, true)
        }
        return ByteArrayOutputStream().use {
            bitmap.compress(Bitmap.CompressFormat.JPEG, quality, it)
            it.toByteArray()
        }
    }

    private fun emit(signal: String, vararg args: Any) {
        runOnRenderThread { emitSignal(signal, *args) }
    }

    private companion object {
        const val TAG = "JJImagePicker"
        const val REQUEST = 47321
    }
}
