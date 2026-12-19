package com.liuyao.liu_yao

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.media.ExifInterface
import android.os.Build
import java.io.File
import java.io.IOException

private const val MAX_EDGE = 2048

private fun checkedEdge(width: Int, height: Int): Int {
    require(width in 1..32768 && height in 1..32768)
    require(width.toLong() * height <= 160_000_000L)
    return maxOf(width, height)
}

internal fun decodeDeskImage(source: File): Bitmap {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
        // ImageDecoder applies EXIF rotations and reflections as part of decoding.
        return ImageDecoder.decodeBitmap(ImageDecoder.createSource(source)) { decoder, info, _ ->
            val width = info.size.width
            val height = info.size.height
            val edge = checkedEdge(width, height)
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            if (edge > MAX_EDGE) {
                decoder.setTargetSize(
                    maxOf(1, width * MAX_EDGE / edge),
                    maxOf(1, height * MAX_EDGE / edge),
                )
            }
        }
    }

    // Android 7 and 8 require explicit EXIF correction after subsampled decoding.
    val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeFile(source.path, options)
    val edge = checkedEdge(options.outWidth, options.outHeight)
    options.inJustDecodeBounds = false
    options.inSampleSize = 1
    while (edge > MAX_EDGE * options.inSampleSize) options.inSampleSize *= 2
    val orientation = try {
        ExifInterface(source.path).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1)
    } catch (_: IOException) {
        ExifInterface.ORIENTATION_NORMAL
    }
    val image = checkNotNull(BitmapFactory.decodeFile(source.path, options))
    val transform = Matrix()
    when (orientation) {
        ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> transform.setScale(-1f, 1f)
        ExifInterface.ORIENTATION_ROTATE_180 -> transform.setRotate(180f)
        ExifInterface.ORIENTATION_FLIP_VERTICAL -> transform.setScale(1f, -1f)
        ExifInterface.ORIENTATION_TRANSPOSE -> {
            transform.setRotate(90f)
            transform.postScale(-1f, 1f)
        }
        ExifInterface.ORIENTATION_ROTATE_90 -> transform.setRotate(90f)
        ExifInterface.ORIENTATION_TRANSVERSE -> {
            transform.setRotate(-90f)
            transform.postScale(-1f, 1f)
        }
        ExifInterface.ORIENTATION_ROTATE_270 -> transform.setRotate(-90f)
        else -> return image
    }
    return try {
        Bitmap.createBitmap(image, 0, 0, image.width, image.height, transform, true)
    } finally {
        image.recycle()
    }
}
