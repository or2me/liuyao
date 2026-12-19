package com.liuyao.liu_yao

import android.content.ContentResolver
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.net.Uri
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

internal class DeskImages(
    private val context: Context,
    private val preferences: SharedPreferences,
) {
    private companion object {
        const val IMAGE = "desk-image"
        const val STYLE = "desk-style"
        const val MAX_BYTES = 32 * 1024 * 1024

        // Serialize imports, saves and cleanup even when Android recreates the activity.
        val worker = Executors.newSingleThreadExecutor()
        var cleanedUp = false
    }

    @Volatile private var closed = false
    private var draft: File? = null
    private val directory by lazy {
        val folder = File(context.noBackupFilesDir, "desk-images")
        check(folder.isDirectory || folder.mkdirs())
        // A killed process can leave an unfinished import or a superseded image behind.
        if (!cleanedUp) {
            val savedName = preferences.getString(IMAGE, null)
            folder.listFiles()?.forEach { if (it.name != savedName) it.delete() }
            cleanedUp = true
        }
        folder
    }

    fun handle(call: MethodCall, result: MethodChannel.Result) = run(result) {
        when (call.method) {
            "loadDeskStyle" -> preferences.getString(STYLE, null)
            "saveDeskStyle" -> {
                store(STYLE to (call.arguments as String))
                null
            }
            "loadDeskImage" -> savedImage()?.absolutePath
            "saveDeskImage" -> {
                val args = call.arguments as Map<*, *>
                save(args["path"] as String, args["style"] as String)
            }
            "resetDeskImage" -> {
                val old = savedImage()
                store(IMAGE to null, STYLE to (call.arguments as String))
                old?.delete()
                discardDraft()
                null
            }
            "deleteDeskDraft" -> {
                discardDraft()
                null
            }
            else -> error("Unknown desk method")
        }
    }

    fun importImage(uri: Uri, result: MethodChannel.Result) = run(result) {
        require(uri.scheme == ContentResolver.SCHEME_CONTENT)
        val source = File.createTempFile("source-", ".tmp", directory)
        try {
            copySource(uri, source)
            val next = File.createTempFile("draft-", ".jpg", directory)
            try {
                writeDraft(source, next)
                discardDraft()
                draft = next
                next.absolutePath
            } finally {
                if (draft != next) next.delete()
            }
        } finally {
            source.delete()
        }
    }

    private fun copySource(uri: Uri, source: File) {
        // The provider may expose a non-seekable pipe. Bound the actual bytes read.
        checkNotNull(context.contentResolver.openInputStream(uri)).use { input ->
            source.outputStream().use { output ->
                val buffer = ByteArray(64 * 1024)
                var total = 0
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    total += count
                    require(total <= MAX_BYTES)
                    output.write(buffer, 0, count)
                }
            }
        }
    }

    private fun writeDraft(source: File, destination: File) {
        val image = decodeDeskImage(source)
        try {
            destination.outputStream().use {
                check(image.compress(Bitmap.CompressFormat.JPEG, 91, it))
                it.fd.sync()
            }
        } finally {
            image.recycle()
        }
    }

    private fun savedImage(): File? {
        val folder = directory
        val name = preferences.getString(IMAGE, null) ?: return null
        require(name.startsWith("saved-") && name == File(name).name)
        return File(folder, name).takeIf { it.isFile && it.length() > 0 }
    }

    private fun save(path: String, style: String): String {
        val selected = checkNotNull(draft)
        require(path == selected.absolutePath && selected.isFile)
        val old = savedImage()
        // A new path on every save also prevents Flutter reusing a cached FileImage.
        val target = File(directory, "saved-" + selected.name.removePrefix("draft-"))
        check(!target.exists() && selected.renameTo(target))
        try {
            store(IMAGE to target.name, STYLE to style)
        } catch (e: Exception) {
            target.renameTo(selected)
            throw e
        }
        draft = null
        old?.delete()
        return target.absolutePath
    }

    private fun store(vararg changes: Pair<String, String?>) {
        val editor = preferences.edit()
        val rollback = preferences.edit()
        for ((key, value) in changes) {
            rollback.putString(key, preferences.getString(key, null))
            editor.putString(key, value)
        }
        try {
            check(editor.commit())
        } catch (e: Exception) {
            // commit() updates the in-memory values even when the disk write fails.
            rollback.apply()
            throw e
        }
    }

    private fun discardDraft() {
        draft?.delete()
        draft = null
    }

    fun close() {
        closed = true
        worker.execute { discardDraft() }
    }

    private fun run(result: MethodChannel.Result, operation: () -> String?) {
        worker.execute {
            val value = try {
                operation()
            } catch (_: OutOfMemoryError) {
                if (!closed) result.error("desk_image", "图片过大，请换一张图片", null)
                return@execute
            } catch (_: Exception) {
                if (!closed) result.error("desk_image", "无法读取图片或保存案景设置", null)
                return@execute
            }
            if (!closed) result.success(value)
        }
    }
}
