package com.yacreader.neo.network

import com.yacreader.neo.model.RemoteFolderItem
import com.yacreader.neo.model.RemoteLibraryInfo
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import java.io.File
import java.util.UUID
import java.util.concurrent.TimeUnit

class YACReaderServerClient {
    private val client = OkHttpClient.Builder()
        .connectTimeout(12, TimeUnit.SECONDS)
        .readTimeout(25, TimeUnit.SECONDS)
        .build()

    private val requestId = UUID.randomUUID().toString()

    private fun normalizeBase(raw: String): String {
        var s = raw.trim()
        if (!s.startsWith("http://") && !s.startsWith("https://")) {
            s = "http://$s"
        }
        return s.trimEnd('/')
    }

    private fun buildRequest(url: String): Request =
        Request.Builder().url(url).header("x-request-id", requestId).build()

    suspend fun fetchVersion(baseUrl: String): String = withContext(Dispatchers.IO) {
        val url = "${normalizeBase(baseUrl)}/v2/version"
        client.newCall(buildRequest(url)).execute().use { resp ->
            if (!resp.isSuccessful) error("HTTP ${resp.code}")
            resp.body?.string()?.trim() ?: "Unknown"
        }
    }

    suspend fun fetchLibraries(baseUrl: String): List<RemoteLibraryInfo> = withContext(Dispatchers.IO) {
        val url = "${normalizeBase(baseUrl)}/v2/libraries"
        client.newCall(buildRequest(url)).execute().use { resp ->
            if (!resp.isSuccessful) error("HTTP ${resp.code}")
            val body = resp.body?.string() ?: "[]"
            val arr = JSONArray(body)
            buildList {
                for (i in 0 until arr.length()) {
                    val obj = arr.getJSONObject(i)
                    add(
                        RemoteLibraryInfo(
                            id = obj.opt("id")?.toString() ?: "0",
                            name = obj.optString("name", "Library"),
                            uuid = obj.optString("uuid", "").ifBlank { null }
                        )
                    )
                }
            }
        }
    }

    suspend fun fetchFolderContent(baseUrl: String, libraryId: String, folderId: String = "1"): List<RemoteFolderItem> =
        withContext(Dispatchers.IO) {
            val url = "${normalizeBase(baseUrl)}/v2/library/$libraryId/folder/$folderId/content"
            client.newCall(buildRequest(url)).execute().use { resp ->
                if (!resp.isSuccessful) error("HTTP ${resp.code}")
                val arr = JSONArray(resp.body?.string() ?: "[]")
                buildList {
                    for (i in 0 until arr.length()) {
                        val obj = arr.getJSONObject(i)
                        val type = obj.optString("type", "")
                        val id = obj.opt("id")?.toString() ?: UUID.randomUUID().toString()
                        if (type == "folder") {
                            add(
                                RemoteFolderItem(
                                    id = id,
                                    name = obj.optString("folder_name", obj.optString("name", "Folder")),
                                    isFolder = true
                                )
                            )
                        } else {
                            add(
                                RemoteFolderItem(
                                    id = id,
                                    name = obj.optString("file_name", obj.optString("title", "Comic")),
                                    isFolder = false,
                                    hash = obj.optString("hash", "").ifBlank { null },
                                    numPages = obj.optInt("num_pages", 0),
                                    currentPage = obj.optInt("current_page", 1),
                                    fileSize = obj.optLong("file_size", 0L),
                                    isRead = obj.optBoolean("read", obj.optInt("read", 0) != 0)
                                )
                            )
                        }
                    }
                }
            }
        }

    suspend fun openRemoteComic(baseUrl: String, libraryId: String, comicId: String): Int = withContext(Dispatchers.IO) {
        val url = "${normalizeBase(baseUrl)}/v2/library/$libraryId/comic/$comicId/remote"
        client.newCall(buildRequest(url)).execute().use { resp ->
            val text = resp.body?.string() ?: ""
            for (line in text.lines()) {
                if (line.startsWith("numPages:")) {
                    line.removePrefix("numPages:").trim().toIntOrNull()?.let { return@withContext it }
                }
            }
            0
        }
    }

    suspend fun fetchRemotePage(baseUrl: String, libraryId: String, comicId: String, page: Int): ByteArray? =
        withContext(Dispatchers.IO) {
            val url = "${normalizeBase(baseUrl)}/v2/library/$libraryId/comic/$comicId/page/$page/remote"
            client.newCall(buildRequest(url)).execute().use { resp ->
                if (!resp.isSuccessful) return@withContext null
                resp.body?.bytes()
            }
        }

    suspend fun updateRemoteProgress(baseUrl: String, libraryId: String, comicId: String, currentPage: Int) =
        withContext(Dispatchers.IO) {
            val url = "${normalizeBase(baseUrl)}/v2/library/$libraryId/comic/$comicId/update"
            val body = "currentPage=$currentPage".toRequestBody("application/x-www-form-urlencoded".toMediaType())
            val req = Request.Builder().url(url).header("x-request-id", requestId).post(body).build()
            runCatching { client.newCall(req).execute().close() }
        }

    suspend fun downloadComicFile(baseUrl: String, libraryId: String, comicId: String, fileName: String, destDir: File): File =
        withContext(Dispatchers.IO) {
            val url = "${normalizeBase(baseUrl)}/v3/library/$libraryId/comic/$comicId/file"
            val dest = File(destDir, fileName)
            client.newCall(buildRequest(url)).execute().use { resp ->
                if (!resp.isSuccessful) error("Download failed: HTTP ${resp.code}")
                resp.body?.byteStream()?.use { input ->
                    dest.outputStream().use { out -> input.copyTo(out) }
                }
            }
            dest
        }
}
