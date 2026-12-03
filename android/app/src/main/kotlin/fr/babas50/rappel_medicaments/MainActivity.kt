package fr.babas50.rappel_medicaments

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Canal « documents » : copie du PDF médecin (ou du modèle d'import Excel) dans Téléchargements (Android 10
 * et plus, sans autorisation), puis ouverture ou envoi par e-mail de ce
 * fichier.
 *
 * Canal « sons » : sélecteur de sonneries Android pour les rappels.
 */
class MainActivity : FlutterActivity() {
    private var pendingSound: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fr.babas50.tictac/sons")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickSound" -> pickSound(call.argument<String>("current"), result)
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fr.babas50.tictac/documents")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "saveToDownloads" -> {
                            val path = call.argument<String>("path")
                            val name = call.argument<String>("name")
                            val mime = call.argument<String>("mime") ?: "application/pdf"
                            if (path == null || name == null) {
                                result.error("args", "Chemin ou nom manquant", null)
                            } else {
                                result.success(saveToDownloads(File(path), name, mime))
                            }
                        }
                        "open" -> {
                            val uri = Uri.parse(call.argument<String>("uri") ?: "")
                            val mime = call.argument<String>("mime") ?: "application/pdf"
                            val view = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, mime)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(Intent.createChooser(view, "Ouvrir le document"))
                            result.success(true)
                        }
                        "email" -> {
                            val uri = Uri.parse(call.argument<String>("uri") ?: "")
                            val to = call.argument<String>("to")
                            val mime = call.argument<String>("mime") ?: "application/pdf"
                            val send = Intent(Intent.ACTION_SEND).apply {
                                type = mime
                                putExtra(Intent.EXTRA_STREAM, uri)
                                if (to != null) putExtra(Intent.EXTRA_EMAIL, arrayOf(to))
                                putExtra(Intent.EXTRA_SUBJECT, call.argument<String>("subject") ?: "")
                                putExtra(Intent.EXTRA_TEXT, call.argument<String>("body") ?: "")
                                clipData = ClipData.newRawUri("", uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                // Ne propose que les applis de messagerie.
                                selector = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:"))
                            }
                            startActivity(send)
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: ActivityNotFoundException) {
                    result.success(false)
                } catch (e: Exception) {
                    result.error("documents", e.message, null)
                }
            }
    }

    /**
     * Ouvre le sélecteur de sonneries. [current] : adresse de la sonnerie
     * actuelle, « default » pour le son du téléphone, null pour « Aucun ».
     * Renvoie {uri, title} (uri vide = son par défaut), {silent: true}, ou
     * null si la personne annule.
     */
    private fun pickSound(current: String?, result: MethodChannel.Result) {
        pendingSound?.success(null)
        pendingSound = result
        val existing: Uri? = when (current) {
            null -> null
            "default" -> Settings.System.DEFAULT_NOTIFICATION_URI
            else -> Uri.parse(current)
        }
        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
            putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE,
                RingtoneManager.TYPE_NOTIFICATION or RingtoneManager.TYPE_ALARM)
            putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "Sonnerie des rappels")
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, true)
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
            putExtra(RingtoneManager.EXTRA_RINGTONE_DEFAULT_URI, Settings.System.DEFAULT_NOTIFICATION_URI)
            putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, existing)
        }
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, PICK_SOUND)
        } catch (e: ActivityNotFoundException) {
            pendingSound = null
            result.error("sons", "Aucun sélecteur de sonneries sur ce téléphone", null)
        }
    }

    @Deprecated("Deprecated in Java")
    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_SOUND) return
        val result = pendingSound ?: return
        pendingSound = null
        if (resultCode != RESULT_OK || data == null) {
            result.success(null)
            return
        }
        val uri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI, Uri::class.java)
        } else {
            data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
        }
        when {
            uri == null -> result.success(mapOf("silent" to true))
            uri == Settings.System.DEFAULT_NOTIFICATION_URI ||
                RingtoneManager.isDefault(uri) -> result.success(mapOf("uri" to "", "title" to ""))
            else -> {
                val title = try {
                    RingtoneManager.getRingtone(this, uri)?.getTitle(this) ?: ""
                } catch (e: Exception) {
                    ""
                }
                result.success(mapOf("uri" to uri.toString(), "title" to title))
            }
        }
    }

    /** Copie [file] dans Téléchargements et renvoie son adresse content://, ou null avant Android 10. */
    private fun saveToDownloads(file: File, name: String, mime: String): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return null
        val resolver = applicationContext.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, mime)
            put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values) ?: return null
        resolver.openOutputStream(uri)?.use { out ->
            file.inputStream().use { input -> input.copyTo(out) }
        }
        val done = ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }
        resolver.update(uri, done, null, null)
        return uri.toString()
    }

    companion object {
        private const val PICK_SOUND = 4207
    }
}
