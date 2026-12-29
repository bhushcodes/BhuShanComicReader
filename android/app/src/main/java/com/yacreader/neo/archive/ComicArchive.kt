package com.yacreader.neo.archive

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import com.github.junrar.Archive
import org.apache.commons.compress.archivers.sevenz.SevenZFile
import org.apache.commons.compress.archivers.tar.TarArchiveInputStream
import java.io.ByteArrayOutputStream
import java.io.Closeable
import java.io.File
import java.io.FileInputStream
import java.security.MessageDigest
import java.util.zip.ZipFile

interface ComicArchive : Closeable {
    val pageCount: Int
    fun pageBitmap(index: Int, maxDim: Int = 2400): Bitmap?
    fun extractComicInfoXml(): ParsedComicInfo?
}

object SupportedFormats {
    val imageExtensions = setOf("jpg", "jpeg", "png", "webp", "gif", "bmp")
    val zipExtensions = setOf("cbz", "zip", "epub")
    val sevenZExtensions = setOf("cb7", "7z")
    val tarExtensions = setOf("cbt", "tar")
    val rarExtensions = setOf("cbr", "rar")
    val pdfExtensions = setOf("pdf")
    val allExtensions = zipExtensions + sevenZExtensions + tarExtensions + rarExtensions + pdfExtensions + imageExtensions

    fun isImageName(name: String): Boolean {
        val base = name.substringAfterLast('/')
        if (name.contains("__MACOSX") || base.startsWith("._")) return false
        val ext = base.substringAfterLast('.', "").lowercase()
        return ext in imageExtensions
    }

    fun decodeSampledBitmap(bytes: ByteArray, maxDim: Int): Bitmap? {
        val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)
        var sample = 1
        while (opts.outWidth / sample > maxDim || opts.outHeight / sample > maxDim) {
            sample *= 2
        }
        val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sample }
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, decodeOpts)
    }
}

class ZipComicArchive(file: File) : ComicArchive {
    private val zip = ZipFile(file)
    private val imageEntries: List<String>
    private val xmlEntryName: String?

    init {
        val allNames = zip.entries().asSequence().filter { !it.isDirectory }.map { it.name }.toList()
        imageEntries = NaturalSort.sort(allNames.filter { SupportedFormats.isImageName(it) })
        xmlEntryName = allNames.firstOrNull { it.substringAfterLast('/').equals("comicinfo.xml", ignoreCase = true) }
    }

    override val pageCount: Int get() = imageEntries.size

    @Synchronized
    override fun pageBitmap(index: Int, maxDim: Int): Bitmap? {
        if (index !in imageEntries.indices) return null
        val entry = zip.getEntry(imageEntries[index]) ?: return null
        val bytes = zip.getInputStream(entry).use { it.readBytes() }
        return SupportedFormats.decodeSampledBitmap(bytes, maxDim)
    }

    @Synchronized
    override fun extractComicInfoXml(): ParsedComicInfo? {
        val name = xmlEntryName ?: return null
        val entry = zip.getEntry(name) ?: return null
        val bytes = zip.getInputStream(entry).use { it.readBytes() }
        return ComicInfoXmlParser.parse(bytes)
    }

    override fun close() {
        zip.close()
    }
}

class SevenZComicArchive(private val file: File) : ComicArchive {
    private val imageNames: List<String>
    private val xmlName: String?

    init {
        val names = mutableListOf<String>()
        SevenZFile.builder().setFile(file).get().use { sz ->
            var entry = sz.nextEntry
            while (entry != null) {
                if (!entry.isDirectory) names.add(entry.name)
                entry = sz.nextEntry
            }
        }
        imageNames = NaturalSort.sort(names.filter { SupportedFormats.isImageName(it) })
        xmlName = names.firstOrNull { it.substringAfterLast('/').equals("comicinfo.xml", ignoreCase = true) }
    }

    override val pageCount: Int get() = imageNames.size

    @Synchronized
    override fun pageBitmap(index: Int, maxDim: Int): Bitmap? {
        if (index !in imageNames.indices) return null
        val target = imageNames[index]
        SevenZFile.builder().setFile(file).get().use { sz ->
            var entry = sz.nextEntry
            while (entry != null) {
                if (!entry.isDirectory && entry.name == target) {
                    val buf = ByteArray(entry.size.toInt().coerceAtLeast(0))
                    var read = 0
                    while (read < buf.size) {
                        val n = sz.read(buf, read, buf.size - read)
                        if (n <= 0) break
                        read += n
                    }
                    return SupportedFormats.decodeSampledBitmap(buf, maxDim)
                }
                entry = sz.nextEntry
            }
        }
        return null
    }

    @Synchronized
    override fun extractComicInfoXml(): ParsedComicInfo? {
        val target = xmlName ?: return null
        SevenZFile.builder().setFile(file).get().use { sz ->
            var entry = sz.nextEntry
            while (entry != null) {
                if (!entry.isDirectory && entry.name == target) {
                    val buf = ByteArray(entry.size.toInt().coerceAtLeast(0))
                    var read = 0
                    while (read < buf.size) {
                        val n = sz.read(buf, read, buf.size - read)
                        if (n <= 0) break
                        read += n
                    }
                    return ComicInfoXmlParser.parse(buf)
                }
                entry = sz.nextEntry
            }
        }
        return null
    }

    override fun close() {}
}

class TarComicArchive(private val file: File) : ComicArchive {
    private val imageNames: List<String>
    private val xmlName: String?

    init {
        val names = mutableListOf<String>()
        TarArchiveInputStream(FileInputStream(file)).use { tar ->
            var entry = tar.nextEntry
            while (entry != null) {
                if (!entry.isDirectory) names.add(entry.name)
                entry = tar.nextEntry
            }
        }
        imageNames = NaturalSort.sort(names.filter { SupportedFormats.isImageName(it) })
        xmlName = names.firstOrNull { it.substringAfterLast('/').equals("comicinfo.xml", ignoreCase = true) }
    }

    override val pageCount: Int get() = imageNames.size

    @Synchronized
    override fun pageBitmap(index: Int, maxDim: Int): Bitmap? {
        if (index !in imageNames.indices) return null
        val target = imageNames[index]
        TarArchiveInputStream(FileInputStream(file)).use { tar ->
            var entry = tar.nextEntry
            while (entry != null) {
                if (!entry.isDirectory && entry.name == target) {
                    val bytes = tar.readBytes()
                    return SupportedFormats.decodeSampledBitmap(bytes, maxDim)
                }
                entry = tar.nextEntry
            }
        }
        return null
    }

    @Synchronized
    override fun extractComicInfoXml(): ParsedComicInfo? {
        val target = xmlName ?: return null
        TarArchiveInputStream(FileInputStream(file)).use { tar ->
            var entry = tar.nextEntry
            while (entry != null) {
                if (!entry.isDirectory && entry.name == target) {
                    return ComicInfoXmlParser.parse(tar.readBytes())
                }
                entry = tar.nextEntry
            }
        }
        return null
    }

    override fun close() {}
}

class RarComicArchive(file: File) : ComicArchive {
    private val archive = Archive(file)
    private val imageNames: List<String>
    private val xmlName: String?

    init {
        val names = archive.fileHeaders.filter { !it.isDirectory }.map { it.fileName }
        imageNames = NaturalSort.sort(names.filter { SupportedFormats.isImageName(it) })
        xmlName = names.firstOrNull { it.substringAfterLast('/').substringAfterLast('\\').equals("comicinfo.xml", ignoreCase = true) }
    }

    override val pageCount: Int get() = imageNames.size

    @Synchronized
    override fun pageBitmap(index: Int, maxDim: Int): Bitmap? {
        if (index !in imageNames.indices) return null
        val target = imageNames[index]
        val header = archive.fileHeaders.firstOrNull { it.fileName == target } ?: return null
        val out = ByteArrayOutputStream()
        archive.extractFile(header, out)
        return SupportedFormats.decodeSampledBitmap(out.toByteArray(), maxDim)
    }

    @Synchronized
    override fun extractComicInfoXml(): ParsedComicInfo? {
        val target = xmlName ?: return null
        val header = archive.fileHeaders.firstOrNull { it.fileName == target } ?: return null
        val out = ByteArrayOutputStream()
        archive.extractFile(header, out)
        return ComicInfoXmlParser.parse(out.toByteArray())
    }

    override fun close() {
        archive.close()
    }
}

class PdfComicArchive(file: File) : ComicArchive {
    private val pfd = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
    private val renderer = PdfRenderer(pfd)

    override val pageCount: Int get() = renderer.pageCount

    @Synchronized
    override fun pageBitmap(index: Int, maxDim: Int): Bitmap? {
        if (index !in 0 until renderer.pageCount) return null
        renderer.openPage(index).use { page ->
            val scale = (maxDim.toFloat() / maxOf(page.width, page.height).coerceAtLeast(1)).coerceIn(1.0f, 2.5f)
            val w = (page.width * scale).toInt().coerceAtLeast(1)
            val h = (page.height * scale).toInt().coerceAtLeast(1)
            val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            Canvas(bitmap).drawColor(Color.WHITE)
            page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
            return bitmap
        }
    }

    override fun extractComicInfoXml(): ParsedComicInfo? = null

    override fun close() {
        renderer.close()
        pfd.close()
    }
}

class FolderComicArchive(file: File) : ComicArchive {
    private val imageFiles: List<File>
    private val xmlFile: File?

    init {
        if (file.isDirectory) {
            val all = file.listFiles()?.toList().orEmpty()
            val imgs = all.filter { it.isFile && SupportedFormats.isImageName(it.name) }
            val map = imgs.associateBy { it.name }
            imageFiles = NaturalSort.sort(imgs.map { it.name }).mapNotNull { map[it] }
            xmlFile = all.firstOrNull { it.isFile && it.name.equals("comicinfo.xml", ignoreCase = true) }
        } else {
            imageFiles = listOf(file)
            xmlFile = null
        }
    }

    override val pageCount: Int get() = imageFiles.size

    override fun pageBitmap(index: Int, maxDim: Int): Bitmap? {
        if (index !in imageFiles.indices) return null
        return SupportedFormats.decodeSampledBitmap(imageFiles[index].readBytes(), maxDim)
    }

    override fun extractComicInfoXml(): ParsedComicInfo? {
        val f = xmlFile ?: return null
        return ComicInfoXmlParser.parse(f.readBytes())
    }

    override fun close() {}
}

object ComicArchiveFactory {
    fun open(file: File): ComicArchive {
        if (file.isDirectory) return FolderComicArchive(file)
        return when (file.extension.lowercase()) {
            in SupportedFormats.zipExtensions -> ZipComicArchive(file)
            in SupportedFormats.sevenZExtensions -> SevenZComicArchive(file)
            in SupportedFormats.tarExtensions -> TarComicArchive(file)
            in SupportedFormats.rarExtensions -> RarComicArchive(file)
            in SupportedFormats.pdfExtensions -> PdfComicArchive(file)
            in SupportedFormats.imageExtensions -> FolderComicArchive(file)
            else -> throw IllegalArgumentException("Unsupported format: .${file.extension}")
        }
    }

    fun computeHash(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        if (file.isDirectory) {
            return digest.digest(file.absolutePath.toByteArray()).joinToString("") { "%02x".format(it) }
        }
        val size = file.length()
        digest.update(size.toString().toByteArray())
        FileInputStream(file).use { fis ->
            val buf = ByteArray(65_536)
            val n = fis.read(buf)
            if (n > 0) digest.update(buf, 0, n)
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }
}
