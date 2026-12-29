package com.yacreader.neo.ui

import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Book
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Slider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.yacreader.neo.model.CollectionEntity
import com.yacreader.neo.model.ComicEntity
import com.yacreader.neo.theme.LocalNeoPalette
import com.yacreader.neo.theme.NeoBadge
import com.yacreader.neo.theme.NeoBrutalButton
import com.yacreader.neo.theme.NeoBrutalCard
import java.io.File

@Composable
fun ComicGridCard(
    comic: ComicEntity,
    collections: List<CollectionEntity>,
    onOpen: () -> Unit,
    onToggleFavorite: () -> Unit,
    onToggleRead: () -> Unit,
    onAddToCollection: (Long) -> Unit,
    onEditMetadata: () -> Unit,
    onRemove: () -> Unit,
    onDeleteFile: () -> Unit,
    modifier: Modifier = Modifier
) {
    val palette = LocalNeoPalette.current
    var showMenu by remember { mutableStateOf(false) }

    NeoBrutalCard(modifier = modifier.clickable(onClick = onOpen)) {
        Column(modifier = Modifier.padding(8.dp)) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(190.dp)
                    .background(palette.surfaceAlt)
                    .border(2.dp, palette.border)
            ) {
                val coverBmp = remember(comic.coverPath) {
                    if (comic.coverPath.isNotBlank() && File(comic.coverPath).exists()) {
                        BitmapFactory.decodeFile(comic.coverPath)?.asImageBitmap()
                    } else null
                }
                if (coverBmp != null) {
                    Image(
                        bitmap = coverBmp,
                        contentDescription = comic.displayTitle,
                        contentScale = ContentScale.Crop,
                        modifier = Modifier.fillMaxSize()
                    )
                } else {
                    Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        Icon(Icons.Default.Book, contentDescription = null, modifier = Modifier.size(36.dp), tint = palette.text)
                    }
                }

                Row(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .padding(6.dp),
                    horizontalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    if (comic.isFavorite) {
                        Box(
                            modifier = Modifier
                                .background(palette.secondary)
                                .border(1.5.dp, palette.border)
                                .padding(3.dp)
                        ) {
                            Icon(Icons.Default.Favorite, contentDescription = null, modifier = Modifier.size(12.dp), tint = Color(0xFF171717))
                        }
                    }
                    if (comic.isRead) {
                        NeoBadge("READ", palette.accent)
                    } else if (comic.hasBeenOpened && comic.numPages > 0) {
                        NeoBadge("${comic.currentPage}/${comic.numPages}", palette.primary)
                    }
                }
            }

            Spacer(Modifier.height(6.dp))

            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = comic.displayTitle,
                        color = palette.text,
                        fontWeight = FontWeight.Black,
                        fontSize = 13.sp,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = comic.metadata.series.ifBlank { comic.fileType.displayName },
                        color = palette.mutedText,
                        fontSize = 11.sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                Box {
                    IconButton(onClick = { showMenu = true }, modifier = Modifier.size(28.dp)) {
                        Icon(Icons.Default.MoreVert, contentDescription = "Options", tint = palette.text)
                    }
                    DropdownMenu(expanded = showMenu, onDismissRequest = { showMenu = false }) {
                        DropdownMenuItem(text = { Text("Open Reader") }, onClick = { showMenu = false; onOpen() })
                        DropdownMenuItem(
                            text = { Text(if (comic.isFavorite) "Remove Favorite" else "Add to Favorites") },
                            onClick = { showMenu = false; onToggleFavorite() }
                        )
                        DropdownMenuItem(
                            text = { Text(if (comic.isRead) "Mark Unread" else "Mark Read") },
                            onClick = { showMenu = false; onToggleRead() }
                        )
                        collections.forEach { col ->
                            DropdownMenuItem(
                                text = { Text("Add to: ${col.name}") },
                                onClick = { showMenu = false; onAddToCollection(col.id) }
                            )
                        }
                        DropdownMenuItem(text = { Text("Edit Metadata") }, onClick = { showMenu = false; onEditMetadata() })
                        DropdownMenuItem(text = { Text("Remove from Library") }, onClick = { showMenu = false; onRemove() })
                        DropdownMenuItem(text = { Text("Delete File") }, onClick = { showMenu = false; onDeleteFile() })
                    }
                }
            }

            Spacer(Modifier.height(6.dp))

            // Progress bar
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(8.dp)
                    .background(palette.surfaceAlt)
                    .border(1.5.dp, palette.border)
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth(comic.progressFraction)
                        .height(8.dp)
                        .background(if (comic.isRead) palette.accent else palette.primary)
                )
            }
        }
    }
}

@Composable
fun MetadataEditorDialog(
    comic: ComicEntity,
    onDismiss: () -> Unit,
    onSave: (ComicEntity) -> Unit
) {
    var title by remember { mutableStateOf(comic.metadata.title) }
    var series by remember { mutableStateOf(comic.metadata.series) }
    var number by remember { mutableStateOf(comic.metadata.number) }
    var volume by remember { mutableStateOf(comic.metadata.volume) }
    var publisher by remember { mutableStateOf(comic.metadata.publisher) }
    var writer by remember { mutableStateOf(comic.metadata.writer) }
    var artist by remember { mutableStateOf(comic.metadata.artist) }
    var genre by remember { mutableStateOf(comic.metadata.genre) }
    var pubDate by remember { mutableStateOf(comic.metadata.publicationDate) }
    var synopsis by remember { mutableStateOf(comic.metadata.synopsis) }
    var rating by remember { mutableFloatStateOf(comic.rating) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("EDIT METADATA", fontWeight = FontWeight.Black) },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("Title") }, singleLine = true)
                OutlinedTextField(value = series, onValueChange = { series = it }, label = { Text("Series") }, singleLine = true)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = number, onValueChange = { number = it }, label = { Text("Issue #") }, modifier = Modifier.weight(1f), singleLine = true)
                    OutlinedTextField(value = volume, onValueChange = { volume = it }, label = { Text("Volume") }, modifier = Modifier.weight(1f), singleLine = true)
                }
                OutlinedTextField(value = publisher, onValueChange = { publisher = it }, label = { Text("Publisher") }, singleLine = true)
                OutlinedTextField(value = writer, onValueChange = { writer = it }, label = { Text("Writer") }, singleLine = true)
                OutlinedTextField(value = artist, onValueChange = { artist = it }, label = { Text("Artist") }, singleLine = true)
                OutlinedTextField(value = genre, onValueChange = { genre = it }, label = { Text("Genre") }, singleLine = true)
                OutlinedTextField(value = pubDate, onValueChange = { pubDate = it }, label = { Text("Date") }, singleLine = true)
                OutlinedTextField(value = synopsis, onValueChange = { synopsis = it }, label = { Text("Description / Synopsis") }, maxLines = 4)
                Text("Rating: ${rating.toInt()}/5", fontWeight = FontWeight.Bold)
                Slider(value = rating, onValueChange = { rating = it }, valueRange = 0f..5f, steps = 9)
            }
        },
        confirmButton = {
            NeoBrutalButton(text = "SAVE", onClick = {
                onSave(
                    comic.copy(
                        rating = rating,
                        metadata = comic.metadata.copy(
                            title = title,
                            series = series,
                            number = number,
                            volume = volume,
                            publisher = publisher,
                            writer = writer,
                            artist = artist,
                            genre = genre,
                            publicationDate = pubDate,
                            synopsis = synopsis
                        )
                    )
                )
            })
        },
        dismissButton = {
            NeoBrutalButton(text = "CANCEL", fill = Color.White, onClick = onDismiss)
        }
    )
}
