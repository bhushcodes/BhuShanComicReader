package com.yacreader.neo.archive

import android.util.Xml
import com.yacreader.neo.model.ComicMetadata
import org.xmlpull.v1.XmlPullParser
import java.io.ByteArrayInputStream

data class ParsedComicInfo(
    val metadata: ComicMetadata,
    val isManga: Boolean
)

object ComicInfoXmlParser {
    fun parse(data: ByteArray): ParsedComicInfo {
        val parser = Xml.newPullParser()
        parser.setInput(ByteArrayInputStream(data), "UTF-8")

        var title = ""
        var series = ""
        var number = ""
        var volume = ""
        var publisher = ""
        var writer = ""
        var artist = ""
        var penciller = ""
        var inker = ""
        var colorist = ""
        var letterer = ""
        var coverArtist = ""
        var editor = ""
        var genre = ""
        var synopsis = ""
        var storyArc = ""
        var characters = ""
        var tags = ""
        var notes = ""
        var comicVineID = ""
        var year = ""
        var month = ""
        var day = ""
        var isManga = false

        var currentTag = ""
        var eventType = parser.eventType
        while (eventType != XmlPullParser.END_DOCUMENT) {
            when (eventType) {
                XmlPullParser.START_TAG -> currentTag = parser.name ?: ""
                XmlPullParser.TEXT -> {
                    val value = parser.text?.trim() ?: ""
                    if (value.isNotEmpty()) {
                        when (currentTag) {
                            "Title" -> title = value
                            "Series" -> series = value
                            "Number" -> number = value
                            "Volume" -> volume = value
                            "Publisher" -> publisher = value
                            "Writer" -> writer = value
                            "Penciller" -> {
                                penciller = value
                                if (artist.isEmpty()) artist = value
                            }
                            "Inker" -> inker = value
                            "Colorist" -> colorist = value
                            "Letterer" -> letterer = value
                            "CoverArtist" -> coverArtist = value
                            "Editor" -> editor = value
                            "Genre" -> genre = value
                            "Summary" -> synopsis = value
                            "StoryArc" -> storyArc = value
                            "Characters" -> characters = value
                            "Tags" -> tags = value
                            "Notes" -> notes = value
                            "Year" -> year = value
                            "Month" -> month = value
                            "Day" -> day = value
                            "Manga" -> {
                                if (value.equals("yes", ignoreCase = true) ||
                                    value.equals("yesandrighttoleft", ignoreCase = true)
                                ) {
                                    isManga = true
                                }
                            }
                            "Web" -> {
                                if (value.contains("comicvine", ignoreCase = true)) {
                                    val last = value.trimEnd('/').substringAfterLast('/')
                                    val digits = last.replace("4000-", "")
                                    if (digits.all { it.isDigit() }) {
                                        comicVineID = digits
                                    }
                                }
                            }
                        }
                    }
                }
                XmlPullParser.END_TAG -> currentTag = ""
            }
            eventType = parser.next()
        }

        val pubDate = if (year.isNotEmpty()) {
            val d = day.toIntOrNull()?.let { "%02d".format(it) } ?: "01"
            val m = month.toIntOrNull()?.let { "%02d".format(it) } ?: "01"
            "$d/$m/$year"
        } else ""

        return ParsedComicInfo(
            metadata = ComicMetadata(
                title = title,
                series = series,
                number = number,
                volume = volume,
                publisher = publisher,
                writer = writer,
                artist = artist,
                penciller = penciller,
                inker = inker,
                colorist = colorist,
                letterer = letterer,
                coverArtist = coverArtist,
                editor = editor,
                genre = genre,
                publicationDate = pubDate,
                synopsis = synopsis,
                storyArc = storyArc,
                characters = characters,
                tags = tags,
                notes = notes,
                comicVineID = comicVineID
            ),
            isManga = isManga
        )
    }
}
