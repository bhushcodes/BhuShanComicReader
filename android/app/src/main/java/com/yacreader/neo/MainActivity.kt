package com.yacreader.neo

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.CollectionsBookmark
import androidx.compose.material.icons.filled.Dns
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.LibraryBooks
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationRail
import androidx.compose.material3.NavigationRailItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.yacreader.neo.model.AndroidNavTab
import com.yacreader.neo.model.ComicEntity
import com.yacreader.neo.theme.LocalNeoPalette
import com.yacreader.neo.theme.NeoBadge
import com.yacreader.neo.theme.NeoBrutalButton
import com.yacreader.neo.theme.YACReaderNeoTheme
import com.yacreader.neo.ui.CollectionsScreen
import com.yacreader.neo.ui.HomeDashboardScreen
import com.yacreader.neo.ui.LibraryScreen
import com.yacreader.neo.ui.MainViewModel
import com.yacreader.neo.ui.MetadataEditorDialog
import com.yacreader.neo.ui.ReaderScreen
import com.yacreader.neo.ui.RemoteReaderTarget
import com.yacreader.neo.ui.ServerScreen
import com.yacreader.neo.ui.SettingsScreen

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            val vm: MainViewModel = viewModel()
            val themePref by vm.themePreference.collectAsState()
            YACReaderNeoTheme(preference = themePref) {
                YACReaderNeoRoot(vm = vm)
            }
        }
    }
}

@Composable
fun YACReaderNeoRoot(vm: MainViewModel) {
    val palette = LocalNeoPalette.current
    val isTablet = LocalConfiguration.current.screenWidthDp >= 600

    var currentTab by remember { mutableStateOf(AndroidNavTab.HOME) }
    var activeLocalComic by remember { mutableStateOf<ComicEntity?>(null) }
    var activeRemoteTarget by remember { mutableStateOf<RemoteReaderTarget?>(null) }
    var editingComic by remember { mutableStateOf<ComicEntity?>(null) }
    var pendingDeleteComic by remember { mutableStateOf<ComicEntity?>(null) }

    val isScanning by vm.isScanning.collectAsState()
    val scanStatus by vm.scanStatus.collectAsState()

    val filePicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenMultipleDocuments()) { uris ->
        if (uris.isNotEmpty()) vm.importUris(uris)
    }

    val folderPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocumentTree()) { uri ->
        if (uri != null) vm.importFolder(uri)
    }

    if (activeLocalComic != null || activeRemoteTarget != null) {
        ReaderScreen(
            vm = vm,
            localComic = activeLocalComic,
            remoteTarget = activeRemoteTarget,
            onBack = {
                activeLocalComic = null
                activeRemoteTarget = null
            }
        )
        return
    }

    val tabIcons = mapOf(
        AndroidNavTab.HOME to Icons.Default.Home,
        AndroidNavTab.LIBRARY to Icons.Default.LibraryBooks,
        AndroidNavTab.COLLECTIONS to Icons.Default.CollectionsBookmark,
        AndroidNavTab.SERVER to Icons.Default.Dns,
        AndroidNavTab.SETTINGS to Icons.Default.Settings
    )

    Scaffold(
        containerColor = palette.background,
        topBar = {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(palette.surfaceAlt)
                    .statusBarsPadding()
                    .border(2.dp, palette.border)
                    .padding(horizontal = 16.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    NeoBadge("BCR", palette.primary)
                    Text("BhuShanComicReader", fontWeight = FontWeight.Black, fontSize = 15.sp, color = palette.text)
                }
                if (isScanning) {
                    NeoBadge(scanStatus.ifBlank { "Scanning..." }, palette.accent)
                }
            }
        },
        bottomBar = {
            if (!isTablet) {
                NavigationBar(containerColor = palette.surfaceAlt) {
                    AndroidNavTab.entries.forEach { tab ->
                        NavigationBarItem(
                            selected = currentTab == tab,
                            onClick = { currentTab = tab },
                            icon = { Icon(tabIcons[tab]!!, contentDescription = tab.label) },
                            label = { Text(tab.label, fontWeight = FontWeight.Bold, fontSize = 10.sp) }
                        )
                    }
                }
            }
        },
        floatingActionButton = {
            if (currentTab == AndroidNavTab.HOME || currentTab == AndroidNavTab.LIBRARY) {
                FloatingActionButton(
                    onClick = { filePicker.launch(arrayOf("*/*")) },
                    containerColor = palette.primary,
                    contentColor = Color(0xFF171717)
                ) {
                    Icon(Icons.Default.Add, contentDescription = "Import Comics")
                }
            }
        }
    ) { padding ->
        Row(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
        ) {
            if (isTablet) {
                NavigationRail(containerColor = palette.surfaceAlt) {
                    AndroidNavTab.entries.forEach { tab ->
                        NavigationRailItem(
                            selected = currentTab == tab,
                            onClick = { currentTab = tab },
                            icon = { Icon(tabIcons[tab]!!, contentDescription = tab.label) },
                            label = { Text(tab.label, fontWeight = FontWeight.Bold, fontSize = 10.sp) }
                        )
                    }
                }
            }

            Box(modifier = Modifier.weight(1f).fillMaxSize()) {
                when (currentTab) {
                    AndroidNavTab.HOME -> HomeDashboardScreen(
                        vm = vm,
                        onOpenComic = { activeLocalComic = it },
                        onImportFiles = { filePicker.launch(arrayOf("*/*")) },
                        onImportFolder = { folderPicker.launch(null) },
                        onEditMetadata = { editingComic = it },
                        onRequestDeleteFile = { pendingDeleteComic = it }
                    )
                    AndroidNavTab.LIBRARY -> LibraryScreen(
                        vm = vm,
                        onOpenComic = { activeLocalComic = it },
                        onEditMetadata = { editingComic = it },
                        onRequestDeleteFile = { pendingDeleteComic = it }
                    )
                    AndroidNavTab.COLLECTIONS -> CollectionsScreen(
                        vm = vm,
                        onOpenComic = { activeLocalComic = it }
                    )
                    AndroidNavTab.SERVER -> ServerScreen(
                        vm = vm,
                        onStreamRemoteComic = { url, libId, cid ->
                            activeRemoteTarget = RemoteReaderTarget(url, libId, cid)
                        }
                    )
                    AndroidNavTab.SETTINGS -> SettingsScreen(vm = vm)
                }
            }
        }
    }

    editingComic?.let { comic ->
        MetadataEditorDialog(
            comic = comic,
            onDismiss = { editingComic = null },
            onSave = {
                vm.updateComic(it)
                editingComic = null
            }
        )
    }

    pendingDeleteComic?.let { comic ->
        AlertDialog(
            onDismissRequest = { pendingDeleteComic = null },
            title = { Text("DELETE COMIC FILE?", fontWeight = FontWeight.Black) },
            text = { Text("This will permanently delete \"${comic.fileName}\" from app storage.") },
            confirmButton = {
                NeoBrutalButton("DELETE", fill = palette.secondary, onClick = {
                    vm.deleteComicFile(comic)
                    pendingDeleteComic = null
                })
            },
            dismissButton = {
                NeoBrutalButton("CANCEL", fill = Color.White, onClick = { pendingDeleteComic = null })
            }
        )
    }
}
