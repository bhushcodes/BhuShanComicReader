package com.yacreader.neo.ui

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.compose.ui.graphics.ColorMatrix
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Bookmark
import androidx.compose.material.icons.filled.BookmarkBorder
import androidx.compose.material.icons.filled.RotateRight
import androidx.compose.material.icons.filled.Tune
import androidx.compose.material.icons.filled.ViewCarousel
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Slider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.yacreader.neo.archive.ComicArchive
import com.yacreader.neo.archive.ComicArchiveFactory
import com.yacreader.neo.engine.DoublePageLayout
import com.yacreader.neo.engine.PageCache
import com.yacreader.neo.model.ComicEntity
import com.yacreader.neo.model.ComicFileType
import com.yacreader.neo.model.FitMode
import com.yacreader.neo.model.ReadingMode
import com.yacreader.neo.theme.LocalNeoPalette
import com.yacreader.neo.theme.NeoBrutalButton
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

data class RemoteReaderTarget(
    val serverUrl: String,
    val libraryId: String,
    val comicId: String
)

@Composable
fun ReaderScreen(
    vm: MainViewModel,
    localComic: ComicEntity?,
    remoteTarget: RemoteReaderTarget?,
    onBack: () -> Unit
) {
    BackHandler { onBack() }

    val palette = LocalNeoPalette.current
    val scope = rememberCoroutineScope()
    val pageCache = remember { PageCache() }

    var comicState by remember(localComic?.id) { mutableStateOf(localComic) }
    var archive by remember { mutableStateOf<ComicArchive?>(null) }
    var totalPages by remember { mutableIntStateOf(localComic?.numPages ?: 0) }
    var currentPage by remember { mutableIntStateOf(((localComic?.currentPage ?: 1) - 1).coerceAtLeast(0)) }
    var readingMode by remember {
        mutableStateOf(
            when (localComic?.fileType) {
                ComicFileType.MANGA -> ReadingMode.DOUBLE_MANGA_PAGE
                ComicFileType.WEB_COMIC -> ReadingMode.CONTINUOUS_SCROLL
                else -> vm.defaultReadingMode.value
            }
        )
    }
    var fitMode by remember { mutableStateOf(vm.defaultFitMode.value) }
    var zoomScale by remember { mutableFloatStateOf(1f) }
    var panOffset by remember { mutableStateOf(Offset.Zero) }
    var brightness by remember { mutableFloatStateOf(localComic?.brightness ?: 0f) }
    var contrast by remember { mutableFloatStateOf(localComic?.contrast ?: 100f) }
    var rotation by remember { mutableFloatStateOf(0f) }
    var doubleOffset by remember { mutableIntStateOf(0) }

    var isLoading by remember { mutableStateOf(true) }
    var errorMsg by remember { mutableStateOf<String?>(null) }
    var primaryBmp by remember { mutableStateOf<Bitmap?>(null) }
    var secondaryBmp by remember { mutableStateOf<Bitmap?>(null) }
    val continuousBmps = remember { mutableStateMapOf<Int, Bitmap>() }

    var showOverlays by remember { mutableStateOf(true) }
    var showThumbs by remember { mutableStateOf(false) }
    var showGoToDialog by remember { mutableStateOf(false) }
    var showBookmarksDialog by remember { mutableStateOf(false) }
    var showAdjustDialog by remember { mutableStateOf(false) }
    var goToInput by remember { mutableStateOf("") }

    var doubleLayout by remember { mutableStateOf(DoublePageLayout(0, vm.coverIsSinglePage.value)) }

    DisposableEffect(Unit) {
        onDispose { archive?.close() }
    }

    suspend fun loadBitmap(index: Int): Bitmap? {
        pageCache.get(index)?.let { return it }
        val bmp = withContext(Dispatchers.IO) {
            archive?.pageBitmap(index) ?: remoteTarget?.let { rt ->
                vm.serverClient.fetchRemotePage(rt.serverUrl, rt.libraryId, rt.comicId, index)?.let { bytes ->
                    BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                }
            }
        }
        if (bmp != null) pageCache.put(index, bmp)
        return bmp
    }

    fun persistProgress(pageZeroBased: Int) {
        comicState?.let { c ->
            val oneBased = pageZeroBased + 1
            val updated = c.copy(
                currentPage = oneBased,
                hasBeenOpened = true,
                lastOpenedAt = System.currentTimeMillis() / 1000L,
                isRead = c.isRead || (totalPages > 0 && oneBased >= totalPages),
                brightness = brightness,
                contrast = contrast
            )
            comicState = updated
            vm.updateComic(updated)
        }
        remoteTarget?.let { rt ->
            scope.launch {
                vm.serverClient.updateRemoteProgress(rt.serverUrl, rt.libraryId, rt.comicId, pageZeroBased + 1)
            }
        }
    }

    fun refreshPages() {
        if (totalPages <= 0) return
        scope.launch {
            if (readingMode == ReadingMode.DOUBLE_PAGE || readingMode == ReadingMode.DOUBLE_MANGA_PAGE) {
                doubleLayout.offset = doubleOffset
                val spread = doubleLayout.spread(currentPage)
                val p1 = loadBitmap(spread.primaryIndex)
                if (p1 != null) doubleLayout.updateShape(spread.primaryIndex, p1.width, p1.height)
                val updated = doubleLayout.spread(currentPage)
                val p2 = updated.secondaryIndex?.let { sec ->
                    loadBitmap(sec)?.also { doubleLayout.updateShape(sec, it.width, it.height) }
                }
                if (readingMode == ReadingMode.DOUBLE_MANGA_PAGE && p2 != null) {
                    primaryBmp = p2
                    secondaryBmp = p1
                } else {
                    primaryBmp = p1
                    secondaryBmp = p2
                }
            } else {
                secondaryBmp = null
                primaryBmp = loadBitmap(currentPage)
            }
        }
    }

    fun goToPage(index: Int) {
        if (totalPages <= 0) return
        currentPage = index.coerceIn(0, totalPages - 1)
        zoomScale = 1f
        panOffset = Offset.Zero
        refreshPages()
        persistProgress(currentPage)
    }

    fun stepForward() {
        if (readingMode == ReadingMode.DOUBLE_PAGE || readingMode == ReadingMode.DOUBLE_MANGA_PAGE) {
            goToPage(doubleLayout.nextSpreadStart(currentPage))
        } else {
            goToPage(currentPage + 1)
        }
    }

    fun stepBackward() {
        if (readingMode == ReadingMode.DOUBLE_PAGE || readingMode == ReadingMode.DOUBLE_MANGA_PAGE) {
            goToPage(doubleLayout.previousSpreadStart(currentPage))
        } else {
            goToPage(currentPage - 1)
        }
    }

    LaunchedEffect(localComic?.id, remoteTarget) {
        isLoading = true
        errorMsg = null
        runCatching {
            if (localComic != null) {
                val opened = withContext(Dispatchers.IO) { ComicArchiveFactory.open(File(localComic.filePath)) }
                archive = opened
                totalPages = opened.pageCount
                doubleLayout = DoublePageLayout(opened.pageCount, vm.coverIsSinglePage.value)
                currentPage = (localComic.currentPage - 1).coerceIn(0, (opened.pageCount - 1).coerceAtLeast(0))
            } else if (remoteTarget != null) {
                val count = vm.serverClient.openRemoteComic(remoteTarget.serverUrl, remoteTarget.libraryId, remoteTarget.comicId)
                totalPages = count
                doubleLayout = DoublePageLayout(count, vm.coverIsSinglePage.value)
                currentPage = 0
            }
            isLoading = false
            refreshPages()
        }.onFailure {
            isLoading = false
            errorMsg = it.message ?: "Failed to open comic"
        }
    }

    val colorFilter = remember(brightness, contrast) {
        val c = contrast / 100f
        val t = (1f - c) * 128f + brightness * 2.55f
        val cm = ColorMatrix(
            floatArrayOf(
                c, 0f, 0f, 0f, t,
                0f, c, 0f, 0f, t,
                0f, 0f, c, 0f, t,
                0f, 0f, 0f, 1f, 0f
            )
        )
        ColorFilter.colorMatrix(cm)
    }

    val isBookmarked = comicState?.let { c ->
        val p = currentPage + 1
        c.bookmark1 == p || c.bookmark2 == p || c.bookmark3 == p
    } ?: false

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xFF101010))
    ) {
        if (isLoading) {
            CircularProgressIndicator(modifier = Modifier.align(Alignment.Center), color = palette.primary)
        } else if (errorMsg != null) {
            Column(
                modifier = Modifier.align(Alignment.Center).padding(24.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Text(errorMsg!!, color = Color.White, fontWeight = FontWeight.Bold)
                NeoBrutalButton("BACK", onClick = onBack)
            }
        } else if (readingMode == ReadingMode.CONTINUOUS_SCROLL) {
            LazyColumn(
                modifier = Modifier
                    .fillMaxSize()
                    .clickable { showOverlays = !showOverlays },
                verticalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                items(totalPages) { idx ->
                    val bmp = continuousBmps[idx]
                    LaunchedEffect(idx) {
                        if (continuousBmps[idx] == null) {
                            loadBitmap(idx)?.let { continuousBmps[idx] = it }
                        }
                        if (idx != currentPage) {
                            currentPage = idx
                            persistProgress(idx)
                        }
                    }
                    if (bmp != null) {
                        Image(
                            bitmap = bmp.asImageBitmap(),
                            contentDescription = "Page ${idx + 1}",
                            contentScale = ContentScale.FillWidth,
                            colorFilter = colorFilter,
                            modifier = Modifier.fillMaxWidth()
                        )
                    } else {
                        Box(
                            modifier = Modifier.fillMaxWidth().height(360.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            CircularProgressIndicator(color = palette.primary)
                        }
                    }
                }
            }
        } else {
            val scaleMode = when (fitMode) {
                FitMode.FULL_PAGE -> ContentScale.Fit
                FitMode.TO_WIDTH -> ContentScale.FillWidth
                FitMode.TO_HEIGHT -> ContentScale.FillHeight
                FitMode.FULL_RES -> ContentScale.None
            }

            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .pointerInput(readingMode) {
                        detectTransformGestures { _, pan, zoom, _ ->
                            val nextScale = (zoomScale * zoom).coerceIn(1f, 5f)
                            zoomScale = nextScale
                            panOffset = if (nextScale > 1f) panOffset + pan else Offset.Zero
                        }
                    }
                    .pointerInput(readingMode, currentPage, totalPages) {
                        detectTapGestures(
                            onDoubleTap = {
                                if (zoomScale > 1.05f) {
                                    zoomScale = 1f
                                    panOffset = Offset.Zero
                                } else {
                                    zoomScale = 2.2f
                                }
                            },
                            onTap = { offset ->
                                val w = size.width
                                when {
                                    offset.x < w * 0.28f -> {
                                        if (readingMode == ReadingMode.DOUBLE_MANGA_PAGE) stepForward() else stepBackward()
                                    }
                                    offset.x > w * 0.72f -> {
                                        if (readingMode == ReadingMode.DOUBLE_MANGA_PAGE) stepBackward() else stepForward()
                                    }
                                    else -> showOverlays = !showOverlays
                                }
                            }
                        )
                    }
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxSize()
                        .graphicsLayer(
                            scaleX = zoomScale,
                            scaleY = zoomScale,
                            translationX = panOffset.x,
                            translationY = panOffset.y,
                            rotationZ = rotation
                        ),
                    horizontalArrangement = Arrangement.Center,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    primaryBmp?.let { bmp ->
                        Image(
                            bitmap = bmp.asImageBitmap(),
                            contentDescription = "Page",
                            contentScale = scaleMode,
                            colorFilter = colorFilter,
                            modifier = Modifier
                                .weight(1f)
                                .fillMaxHeight()
                        )
                    }
                    secondaryBmp?.let { bmp2 ->
                        Image(
                            bitmap = bmp2.asImageBitmap(),
                            contentDescription = "Second Page",
                            contentScale = scaleMode,
                            colorFilter = colorFilter,
                            modifier = Modifier
                                .weight(1f)
                                .fillMaxHeight()
                        )
                    }
                }
            }
        }

        // Top Bar Overlay
        if (showOverlays) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(palette.surfaceAlt.copy(alpha = 0.94f))
                    .statusBarsPadding()
                    .border(2.dp, palette.border)
                    .padding(horizontal = 8.dp, vertical = 6.dp)
                    .align(Alignment.TopCenter),
                verticalAlignment = Alignment.CenterVertically
            ) {
                IconButton(onClick = onBack) {
                    Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back", tint = palette.text)
                }
                Text(
                    text = comicState?.displayTitle ?: "Remote Reader",
                    fontWeight = FontWeight.Black,
                    fontSize = 14.sp,
                    color = palette.text,
                    maxLines = 1,
                    modifier = Modifier.weight(1f)
                )
                IconButton(onClick = {
                    comicState?.let { c ->
                        val p = currentPage + 1
                        val updated = when {
                            c.bookmark1 == p -> c.copy(bookmark1 = -1)
                            c.bookmark2 == p -> c.copy(bookmark2 = -1)
                            c.bookmark3 == p -> c.copy(bookmark3 = -1)
                            c.bookmark1 <= 0 -> c.copy(bookmark1 = p)
                            c.bookmark2 <= 0 -> c.copy(bookmark2 = p)
                            else -> c.copy(bookmark3 = p)
                        }
                        comicState = updated
                        vm.updateComic(updated)
                    }
                }) {
                    Icon(
                        if (isBookmarked) Icons.Default.Bookmark else Icons.Default.BookmarkBorder,
                        contentDescription = "Bookmark",
                        tint = if (isBookmarked) palette.secondary else palette.text
                    )
                }
                IconButton(onClick = { showThumbs = !showThumbs }) {
                    Icon(Icons.Default.ViewCarousel, contentDescription = "Thumbnails", tint = palette.text)
                }
                IconButton(onClick = { rotation = (rotation + 90f) % 360f }) {
                    Icon(Icons.Default.RotateRight, contentDescription = "Rotate", tint = palette.text)
                }
                IconButton(onClick = { showAdjustDialog = true }) {
                    Icon(Icons.Default.Tune, contentDescription = "Settings", tint = palette.text)
                }
            }

            // Bottom Bar + Thumbnail Strip
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .align(Alignment.BottomCenter)
            ) {
                if (showThumbs && totalPages > 0) {
                    val indices = if (readingMode == ReadingMode.DOUBLE_MANGA_PAGE) (0 until totalPages).reversed().toList()
                    else (0 until totalPages).toList()
                    LazyRow(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(palette.surfaceAlt.copy(alpha = 0.95f))
                            .border(2.dp, palette.border)
                            .padding(8.dp),
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        items(indices) { idx ->
                            Box(
                                modifier = Modifier
                                    .size(width = 46.dp, height = 62.dp)
                                    .background(if (idx == currentPage) palette.primary else palette.card)
                                    .border(if (idx == currentPage) 3.dp else 1.5.dp, palette.border)
                                    .clickable { goToPage(idx) },
                                contentAlignment = Alignment.Center
                            ) {
                                Text("${idx + 1}", fontWeight = FontWeight.Black, color = Color(0xFF171717), fontSize = 12.sp)
                            }
                        }
                    }
                }

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(palette.surfaceAlt.copy(alpha = 0.94f))
                        .border(2.dp, palette.border)
                        .padding(horizontal = 12.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    NeoBrutalButton("PREV", fill = palette.card, onClick = {
                        if (readingMode == ReadingMode.DOUBLE_MANGA_PAGE) stepForward() else stepBackward()
                    }, compact = true)

                    NeoBrutalButton("PAGE ${currentPage + 1} / $totalPages", onClick = {
                        goToInput = "${currentPage + 1}"
                        showGoToDialog = true
                    }, compact = true)

                    NeoBrutalButton("BM", fill = palette.accent, onClick = { showBookmarksDialog = true }, compact = true)

                    NeoBrutalButton("NEXT", fill = palette.card, onClick = {
                        if (readingMode == ReadingMode.DOUBLE_MANGA_PAGE) stepBackward() else stepForward()
                    }, compact = true)
                }
            }
        }
    }

    if (showGoToDialog) {
        AlertDialog(
            onDismissRequest = { showGoToDialog = false },
            title = { Text("GO TO PAGE (1–$totalPages)", fontWeight = FontWeight.Black) },
            text = {
                OutlinedTextField(value = goToInput, onValueChange = { goToInput = it }, singleLine = true)
            },
            confirmButton = {
                NeoBrutalButton("GO", onClick = {
                    goToInput.toIntOrNull()?.let { p -> goToPage(p - 1) }
                    showGoToDialog = false
                })
            },
            dismissButton = {
                NeoBrutalButton("CANCEL", fill = Color.White, onClick = { showGoToDialog = false })
            }
        )
    }

    if (showBookmarksDialog) {
        AlertDialog(
            onDismissRequest = { showBookmarksDialog = false },
            title = { Text("BOOKMARKS", fontWeight = FontWeight.Black) },
            text = {
                val bms = comicState?.bookmarks.orEmpty()
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    if (bms.isEmpty()) {
                        Text("No bookmarks saved yet. Tap the bookmark icon in the top bar.")
                    } else {
                        bms.forEach { p ->
                            NeoBrutalButton("Jump to Page $p", fill = palette.accent, onClick = {
                                goToPage(p - 1)
                                showBookmarksDialog = false
                            })
                        }
                    }
                }
            },
            confirmButton = {
                NeoBrutalButton("CLOSE", onClick = { showBookmarksDialog = false })
            }
        )
    }

    if (showAdjustDialog) {
        AlertDialog(
            onDismissRequest = { showAdjustDialog = false },
            title = { Text("READER OPTIONS", fontWeight = FontWeight.Black) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Reading Mode", fontWeight = FontWeight.Bold)
                    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        ReadingMode.entries.take(2).forEach { m ->
                            FilterChip(selected = readingMode == m, onClick = { readingMode = m; refreshPages() }, label = { Text(m.displayName, fontSize = 11.sp) })
                        }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        ReadingMode.entries.drop(2).forEach { m ->
                            FilterChip(selected = readingMode == m, onClick = { readingMode = m; refreshPages() }, label = { Text(m.displayName, fontSize = 11.sp) })
                        }
                    }
                    Text("Fit Mode", fontWeight = FontWeight.Bold)
                    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        FitMode.entries.take(2).forEach { f ->
                            FilterChip(selected = fitMode == f, onClick = { fitMode = f }, label = { Text(f.displayName, fontSize = 11.sp) })
                        }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        FitMode.entries.drop(2).forEach { f ->
                            FilterChip(selected = fitMode == f, onClick = { fitMode = f }, label = { Text(f.displayName, fontSize = 11.sp) })
                        }
                    }
                    Text("Brightness: ${brightness.toInt()}")
                    Slider(value = brightness, onValueChange = { brightness = it }, valueRange = -50f..50f)
                    Text("Contrast: ${contrast.toInt()}%")
                    Slider(value = contrast, onValueChange = { contrast = it }, valueRange = 50f..200f)
                    NeoBrutalButton("SHIFT DOUBLE SPREAD", fill = palette.accent, onClick = {
                        doubleOffset = if (doubleOffset == 0) 1 else 0
                        refreshPages()
                    }, compact = true)
                }
            },
            confirmButton = {
                NeoBrutalButton("DONE", onClick = { showAdjustDialog = false })
            }
        )
    }
}
