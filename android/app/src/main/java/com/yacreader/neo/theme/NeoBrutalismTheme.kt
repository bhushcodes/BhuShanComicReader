package com.yacreader.neo.theme

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.yacreader.neo.model.ThemePreference

data class NeoPalette(
    val background: Color,
    val primary: Color,
    val secondary: Color,
    val accent: Color,
    val blue: Color,
    val text: Color,
    val mutedText: Color,
    val border: Color,
    val card: Color,
    val surfaceAlt: Color
)

val LightNeoPalette = NeoPalette(
    background = Color(0xFFF5F0E8),
    primary = Color(0xFFFFD84D),
    secondary = Color(0xFFFF6B6B),
    accent = Color(0xFFA8E6CF),
    blue = Color(0xFF7AA7FF),
    text = Color(0xFF171717),
    mutedText = Color(0xFF4A4A4A),
    border = Color(0xFF171717),
    card = Color(0xFFFFFFFF),
    surfaceAlt = Color(0xFFEAE2D3)
)

val DarkNeoPalette = NeoPalette(
    background = Color(0xFF141414),
    primary = Color(0xFFFFD84D),
    secondary = Color(0xFFFF6B6B),
    accent = Color(0xFFA8E6CF),
    blue = Color(0xFF7AA7FF),
    text = Color(0xFFF5F0E8),
    mutedText = Color(0xFFB5AFA4),
    border = Color(0xFF000000),
    card = Color(0xFF222222),
    surfaceAlt = Color(0xFF2C2C2C)
)

val LocalNeoPalette = staticCompositionLocalOf { LightNeoPalette }

@Composable
fun YACReaderNeoTheme(
    preference: ThemePreference = ThemePreference.LIGHT,
    content: @Composable () -> Unit
) {
    val dark = when (preference) {
        ThemePreference.LIGHT -> false
        ThemePreference.DARK -> true
        ThemePreference.SYSTEM -> isSystemInDarkTheme()
    }
    val palette = if (dark) DarkNeoPalette else LightNeoPalette
    val colorScheme = if (dark) {
        darkColorScheme(
            primary = palette.primary,
            secondary = palette.secondary,
            tertiary = palette.accent,
            background = palette.background,
            surface = palette.card,
            onPrimary = Color(0xFF171717),
            onBackground = palette.text,
            onSurface = palette.text
        )
    } else {
        lightColorScheme(
            primary = palette.primary,
            secondary = palette.secondary,
            tertiary = palette.accent,
            background = palette.background,
            surface = palette.card,
            onPrimary = Color(0xFF171717),
            onBackground = palette.text,
            onSurface = palette.text
        )
    }

    CompositionLocalProvider(LocalNeoPalette provides palette) {
        MaterialTheme(colorScheme = colorScheme, content = content)
    }
}

@Composable
fun NeoBrutalCard(
    modifier: Modifier = Modifier,
    fill: Color? = null,
    cornerRadius: Dp = 6.dp,
    borderWidth: Dp = 2.5.dp,
    shadowOffset: Dp = 4.dp,
    content: @Composable BoxScope.() -> Unit
) {
    val palette = LocalNeoPalette.current
    val shape = RoundedCornerShape(cornerRadius)
    Box(modifier = modifier) {
        // Hard offset shadow
        Box(
            modifier = Modifier
                .matchParentSize()
                .offset(x = shadowOffset, y = shadowOffset)
                .clip(shape)
                .background(palette.border)
        )
        Box(
            modifier = Modifier
                .clip(shape)
                .background(fill ?: palette.card)
                .border(borderWidth, palette.border, shape),
            content = content
        )
    }
}

@Composable
fun NeoBrutalButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    fill: Color? = null,
    textColor: Color = Color(0xFF171717),
    compact: Boolean = false
) {
    val palette = LocalNeoPalette.current
    val shape = RoundedCornerShape(4.dp)
    Box(modifier = modifier) {
        Box(
            modifier = Modifier
                .matchParentSize()
                .offset(x = 3.dp, y = 3.dp)
                .clip(shape)
                .background(palette.border)
        )
        Button(
            onClick = onClick,
            shape = shape,
            border = BorderStroke(2.dp, palette.border),
            colors = ButtonDefaults.buttonColors(
                containerColor = fill ?: palette.primary,
                contentColor = textColor
            ),
            contentPadding = if (compact) PaddingValues(horizontal = 10.dp, vertical = 6.dp)
            else PaddingValues(horizontal = 14.dp, vertical = 10.dp)
        ) {
            Text(
                text = text,
                fontWeight = FontWeight.Black,
                fontSize = if (compact) 11.sp else 13.sp
            )
        }
    }
}

@Composable
fun NeoBadge(
    text: String,
    fill: Color,
    modifier: Modifier = Modifier
) {
    val palette = LocalNeoPalette.current
    Text(
        text = text,
        color = Color(0xFF171717),
        fontSize = 10.sp,
        fontWeight = FontWeight.Black,
        modifier = modifier
            .background(fill)
            .border(1.5.dp, palette.border)
            .padding(horizontal = 6.dp, vertical = 2.dp)
    )
}
