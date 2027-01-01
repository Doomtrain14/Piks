package com.piks.android.ui.components

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.unit.dp
import com.piks.android.ui.theme.PiksThemeColors

/**
 * Ported from web frontend/src/components/Icons.tsx: IconPhotos
 */
@Composable
fun PiksIconPhotos(
    active: Boolean,
    modifier: Modifier = Modifier.size(20.dp),
    inactiveTint: Color? = null,
) {
    val c = PiksThemeColors.current
    val strokeColor = if (active) c.accent else (inactiveTint ?: c.muted)
    val fillColor = if (active) c.accent.copy(alpha = 0.20f) else strokeColor.copy(alpha = 0.08f)
    val sunColor = if (active) Color(0xFFFBBF24) else strokeColor.copy(alpha = 0.85f)
    val hillFill = if (active) c.accent.copy(alpha = 0.72f) else strokeColor.copy(alpha = 0.26f)

    Canvas(modifier = modifier) {
        val s = minOf(size.width, size.height) / 24f
        drawRoundRect(
            color = fillColor,
            topLeft = Offset(3f * s, 4f * s),
            size = Size(18f * s, 16f * s),
            cornerRadius = CornerRadius(3.25f * s, 3.25f * s),
        )
        drawRoundRect(
            color = strokeColor,
            topLeft = Offset(3f * s, 4f * s),
            size = Size(18f * s, 16f * s),
            cornerRadius = CornerRadius(3.25f * s, 3.25f * s),
            style = Stroke(width = 1.7f * s),
        )
        drawCircle(
            color = sunColor,
            radius = 1.65f * s,
            center = Offset(8.5f * s, 9.25f * s),
        )
        val hill = Path().apply {
            moveTo(3.8f * s, 17.5f * s)
            lineTo(9.2f * s, 12.4f * s)
            lineTo(14.1f * s, 15.8f * s)
            lineTo(16.7f * s, 13.8f * s)
            lineTo(20.2f * s, 17.2f * s)
            lineTo(20.2f * s, 18.8f * s)
            lineTo(3.8f * s, 18.8f * s)
            close()
        }
        drawPath(hill, color = hillFill)
        val ridge = Path().apply {
            moveTo(4.2f * s, 16.9f * s)
            lineTo(9.2f * s, 12.4f * s)
            lineTo(14.1f * s, 15.6f * s)
            lineTo(16.7f * s, 13.7f * s)
            lineTo(20.1f * s, 16.6f * s)
        }
        drawPath(
            ridge,
            color = strokeColor,
            style = Stroke(width = 1.5f * s, cap = StrokeCap.Round, join = StrokeJoin.Round),
        )
    }
}

/**
 * Duotone map pin icon matching Piks's bespoke icon language for Places.
 */
@Composable
fun PiksIconPlaces(
    active: Boolean,
    modifier: Modifier = Modifier.size(20.dp),
    inactiveTint: Color? = null,
) {
    val c = PiksThemeColors.current
    val strokeColor = if (active) c.accent else (inactiveTint ?: c.muted)
    val fillColor = if (active) c.accent.copy(alpha = 0.22f) else strokeColor.copy(alpha = 0.08f)

    Canvas(modifier = modifier) {
        val s = minOf(size.width, size.height) / 24f
        val pin = Path().apply {
            moveTo(12f * s, 21f * s)
            cubicTo(12f * s, 21f * s, 5.2f * s, 14.6f * s, 5.2f * s, 9.8f * s)
            cubicTo(5.2f * s, 6.0f * s, 8.2f * s, 3.0f * s, 12f * s, 3.0f * s)
            cubicTo(15.8f * s, 3.0f * s, 18.8f * s, 6.0f * s, 18.8f * s, 9.8f * s)
            cubicTo(18.8f * s, 14.6f * s, 12f * s, 21f * s, 12f * s, 21f * s)
            close()
        }
        drawPath(pin, color = fillColor)
        drawPath(
            pin,
            color = strokeColor,
            style = Stroke(width = 1.75f * s, join = StrokeJoin.Round),
        )
        drawCircle(
            color = if (active) strokeColor else strokeColor.copy(alpha = 0.85f),
            radius = 2.4f * s,
            center = Offset(12f * s, 9.8f * s),
            style = Stroke(width = 1.6f * s),
        )
    }
}

/**
 * Ported from web frontend/src/components/Icons.tsx: IconFavorites
 */
@Composable
fun PiksIconFavorites(
    active: Boolean,
    modifier: Modifier = Modifier.size(20.dp),
    inactiveTint: Color? = null,
) {
    val c = PiksThemeColors.current
    val rose = Color(0xFFF43F5E)
    val strokeColor = if (active) rose else (inactiveTint ?: c.muted)
    val fillColor = if (active) rose.copy(alpha = 0.24f) else strokeColor.copy(alpha = 0.08f)

    Canvas(modifier = modifier) {
        val s = minOf(size.width, size.height) / 24f
        val heart = Path().apply {
            moveTo(12f * s, 19.6f * s)
            cubicTo(12f * s, 19.6f * s, 4f * s, 14.7f * s, 4f * s, 9.25f * s)
            cubicTo(4f * s, 6.55f * s, 6.1f * s, 4.5f * s, 8.65f * s, 4.5f * s)
            cubicTo(10.22f * s, 4.5f * s, 11.42f * s, 5.3f * s, 12f * s, 6.45f * s)
            cubicTo(12.58f * s, 5.3f * s, 13.78f * s, 4.5f * s, 15.35f * s, 4.5f * s)
            cubicTo(17.9f * s, 4.5f * s, 20f * s, 6.55f * s, 20f * s, 9.25f * s)
            cubicTo(20f * s, 14.7f * s, 12f * s, 19.6f * s, 12f * s, 19.6f * s)
            close()
        }
        drawPath(heart, color = fillColor)
        drawPath(
            heart,
            color = strokeColor,
            style = Stroke(width = 1.75f * s, join = StrokeJoin.Round),
        )
        val sheen = Path().apply {
            moveTo(7.5f * s, 8.3f * s)
            quadraticTo(8.3f * s, 7.0f * s, 9.6f * s, 7.0f * s)
        }
        drawPath(
            sheen,
            color = if (active) Color(0xFFFB7185) else strokeColor.copy(alpha = 0.5f),
            style = Stroke(width = 1.5f * s, cap = StrokeCap.Round),
        )
    }
}

/**
 * Ported from web frontend/src/components/Icons.tsx: IconAlbums
 */
@Composable
fun PiksIconAlbums(
    active: Boolean,
    modifier: Modifier = Modifier.size(20.dp),
    inactiveTint: Color? = null,
) {
    val c = PiksThemeColors.current
    val strokeColor = if (active) c.accent else (inactiveTint ?: c.muted)
    val fillColor = if (active) c.accent.copy(alpha = 0.20f) else strokeColor.copy(alpha = 0.08f)

    Canvas(modifier = modifier) {
        val s = minOf(size.width, size.height) / 24f
        val topTab = Path().apply {
            moveTo(6.25f * s, 6.75f * s)
            lineTo(6.25f * s, 5.2f * s)
            quadraticTo(6.25f * s, 3.6f * s, 8.2f * s, 3.6f * s)
            lineTo(15.8f * s, 3.6f * s)
            quadraticTo(17.75f * s, 3.6f * s, 17.75f * s, 5.2f * s)
            lineTo(17.75f * s, 6.75f * s)
        }
        drawPath(
            topTab,
            color = strokeColor.copy(alpha = if (active) 0.8f else 0.6f),
            style = Stroke(width = 1.65f * s, cap = StrokeCap.Round),
        )
        drawRoundRect(
            color = fillColor,
            topLeft = Offset(3.25f * s, 6.75f * s),
            size = Size(17.5f * s, 13.5f * s),
            cornerRadius = CornerRadius(3.25f * s, 3.25f * s),
        )
        drawRoundRect(
            color = strokeColor,
            topLeft = Offset(3.25f * s, 6.75f * s),
            size = Size(17.5f * s, 13.5f * s),
            cornerRadius = CornerRadius(3.25f * s, 3.25f * s),
            style = Stroke(width = 1.7f * s),
        )
        drawRoundRect(
            color = if (active) c.accent else strokeColor.copy(alpha = 0.4f),
            topLeft = Offset(6.5f * s, 10f * s),
            size = Size(4.5f * s, 4.5f * s),
            cornerRadius = CornerRadius(1.1f * s, 1.1f * s),
        )
        val lineColor = if (active) c.accent else strokeColor.copy(alpha = 0.65f)
        drawLine(lineColor, Offset(13.25f * s, 11f * s), Offset(17.5f * s, 11f * s), 1.5f * s, StrokeCap.Round)
        drawLine(lineColor, Offset(13.25f * s, 14f * s), Offset(16.25f * s, 14f * s), 1.5f * s, StrokeCap.Round)
        drawLine(lineColor, Offset(6.5f * s, 17f * s), Offset(17.5f * s, 17f * s), 1.5f * s, StrokeCap.Round)
    }
}

/**
 * Ported from web frontend/src/components/Icons.tsx: IconTrash
 */
@Composable
fun PiksIconTrash(
    active: Boolean,
    modifier: Modifier = Modifier.size(20.dp),
    inactiveTint: Color? = null,
) {
    val c = PiksThemeColors.current
    val strokeColor = if (active) c.danger else (inactiveTint ?: c.muted)
    val fillColor = if (active) c.danger.copy(alpha = 0.18f) else strokeColor.copy(alpha = 0.08f)

    Canvas(modifier = modifier) {
        val s = minOf(size.width, size.height) / 24f
        drawRoundRect(
            color = strokeColor,
            topLeft = Offset(8.5f * s, 4.25f * s),
            size = Size(7f * s, 2.25f * s),
            cornerRadius = CornerRadius(1f * s, 1f * s),
            style = Stroke(width = 1.6f * s),
        )
        drawLine(strokeColor, Offset(4.5f * s, 6.5f * s), Offset(19.5f * s, 6.5f * s), 1.75f * s, StrokeCap.Round)
        val body = Path().apply {
            moveTo(6.4f * s, 6.5f * s)
            lineTo(17.6f * s, 6.5f * s)
            lineTo(16.75f * s, 18.2f * s)
            quadraticTo(16.6f * s, 20.2f * s, 14.5f * s, 20.2f * s)
            lineTo(9.5f * s, 20.2f * s)
            quadraticTo(7.4f * s, 20.2f * s, 7.25f * s, 18.2f * s)
            close()
        }
        drawPath(body, color = fillColor)
        drawPath(body, color = strokeColor, style = Stroke(width = 1.7f * s, join = StrokeJoin.Round))
        val fluteColor = if (active) c.danger else strokeColor.copy(alpha = 0.6f)
        drawLine(fluteColor, Offset(10.2f * s, 10.5f * s), Offset(10.2f * s, 16.4f * s), 1.55f * s, StrokeCap.Round)
        drawLine(fluteColor, Offset(13.8f * s, 10.5f * s), Offset(13.8f * s, 16.4f * s), 1.55f * s, StrokeCap.Round)
    }
}

/**
 * Ported from web frontend/src/components/Icons.tsx: IconSettings (6-blade optical aperture dial)
 */
@Composable
fun PiksIconSettings(
    active: Boolean,
    modifier: Modifier = Modifier.size(20.dp),
    inactiveTint: Color? = null,
) {
    val c = PiksThemeColors.current
    val strokeColor = if (active) c.accent else (inactiveTint ?: c.muted)
    val fillColor = if (active) c.accent.copy(alpha = 0.18f) else strokeColor.copy(alpha = 0.08f)

    Canvas(modifier = modifier) {
        val s = minOf(size.width, size.height) / 24f
        drawCircle(color = fillColor, radius = 8.75f * s, center = Offset(12f * s, 12f * s))
        drawCircle(
            color = strokeColor,
            radius = 8.75f * s,
            center = Offset(12f * s, 12f * s),
            style = Stroke(width = 1.7f * s),
        )
        val hex = Path().apply {
            moveTo(12f * s, 8.4f * s)
            lineTo(15.1f * s, 10.2f * s)
            lineTo(15.1f * s, 13.8f * s)
            lineTo(12f * s, 15.6f * s)
            lineTo(8.9f * s, 13.8f * s)
            lineTo(8.9f * s, 10.2f * s)
            close()
        }
        if (active) drawPath(hex, color = c.accent.copy(alpha = 0.28f))
        drawPath(hex, color = strokeColor, style = Stroke(width = 1.45f * s, join = StrokeJoin.Round))

        val spokeColor = strokeColor.copy(alpha = if (active) 0.7f else 0.55f)
        drawLine(spokeColor, Offset(12f * s, 8.4f * s), Offset(14.5f * s, 3.8f * s), 1.3f * s, StrokeCap.Round)
        drawLine(spokeColor, Offset(15.1f * s, 10.2f * s), Offset(20.1f * s, 10.2f * s), 1.3f * s, StrokeCap.Round)
        drawLine(spokeColor, Offset(15.1f * s, 13.8f * s), Offset(17.6f * s, 18.4f * s), 1.3f * s, StrokeCap.Round)
        drawLine(spokeColor, Offset(12f * s, 15.6f * s), Offset(9.5f * s, 20.2f * s), 1.3f * s, StrokeCap.Round)
        drawLine(spokeColor, Offset(8.9f * s, 13.8f * s), Offset(3.9f * s, 13.8f * s), 1.3f * s, StrokeCap.Round)
        drawLine(spokeColor, Offset(8.9f * s, 10.2f * s), Offset(6.4f * s, 5.6f * s), 1.3f * s, StrokeCap.Round)
    }
}

/**
 * Ported from web frontend/src/components/Icons.tsx: IconAdmin
 */
@Composable
fun PiksIconAdmin(
    active: Boolean,
    modifier: Modifier = Modifier.size(20.dp),
    inactiveTint: Color? = null,
) {
    val c = PiksThemeColors.current
    val strokeColor = if (active) c.accent else (inactiveTint ?: c.muted)

    Canvas(modifier = modifier) {
        val s = minOf(size.width, size.height) / 24f
        val r = CornerRadius(2f * s, 2f * s)
        drawRoundRect(
            color = if (active) c.accent.copy(alpha = 0.2f) else strokeColor.copy(alpha = 0.08f),
            topLeft = Offset(3.25f * s, 4.25f * s),
            size = Size(17.5f * s, 6.5f * s),
            cornerRadius = r,
        )
        drawRoundRect(
            color = strokeColor,
            topLeft = Offset(3.25f * s, 4.25f * s),
            size = Size(17.5f * s, 6.5f * s),
            cornerRadius = r,
            style = Stroke(width = 1.7f * s),
        )
        drawRoundRect(
            color = if (active) c.accent.copy(alpha = 0.14f) else strokeColor.copy(alpha = 0.06f),
            topLeft = Offset(3.25f * s, 13.25f * s),
            size = Size(17.5f * s, 6.5f * s),
            cornerRadius = r,
        )
        drawRoundRect(
            color = strokeColor,
            topLeft = Offset(3.25f * s, 13.25f * s),
            size = Size(17.5f * s, 6.5f * s),
            cornerRadius = r,
            style = Stroke(width = 1.7f * s),
        )
        drawCircle(color = c.success, radius = 1.2f * s, center = Offset(7.2f * s, 7.5f * s))
        drawCircle(
            color = if (active) c.accent else strokeColor.copy(alpha = 0.65f),
            radius = 1.2f * s,
            center = Offset(7.2f * s, 16.5f * s),
        )
        val lineColor = if (active) c.accent else strokeColor.copy(alpha = 0.65f)
        drawLine(lineColor, Offset(10.8f * s, 7.5f * s), Offset(17.2f * s, 7.5f * s), 1.6f * s, StrokeCap.Round)
        drawLine(lineColor, Offset(10.8f * s, 16.5f * s), Offset(17.2f * s, 16.5f * s), 1.6f * s, StrokeCap.Round)
    }
}

/**
 * Ported from web frontend/src/components/Icons.tsx: IconVaultShield
 */
@Composable
fun PiksIconVaultShield(
    active: Boolean = true,
    modifier: Modifier = Modifier.size(19.dp),
) {
    val c = PiksThemeColors.current
    Canvas(modifier = modifier) {
        val s = minOf(size.width, size.height) / 24f
        val shield = Path().apply {
            moveTo(12f * s, 2.8f * s)
            lineTo(19.2f * s, 5.75f * s)
            lineTo(19.2f * s, 11.6f * s)
            cubicTo(19.2f * s, 16.25f * s, 16.15f * s, 19.8f * s, 12f * s, 21.25f * s)
            cubicTo(7.85f * s, 19.8f * s, 4.8f * s, 16.25f * s, 4.8f * s, 11.6f * s)
            lineTo(4.8f * s, 5.75f * s)
            close()
        }
        drawPath(shield, color = c.success.copy(alpha = if (active) 0.24f else 0.14f))
        drawPath(shield, color = c.success, style = Stroke(width = 1.75f * s, join = StrokeJoin.Round))
        val check = Path().apply {
            moveTo(9f * s, 12.1f * s)
            lineTo(11.05f * s, 14.15f * s)
            lineTo(15.3f * s, 9.85f * s)
        }
        drawPath(check, color = c.success, style = Stroke(width = 1.9f * s, cap = StrokeCap.Round, join = StrokeJoin.Round))
    }
}

/**
 * Ported from web frontend/src/components/Icons.tsx: IconVaultLocked
 */
@Composable
fun PiksIconVaultLocked(modifier: Modifier = Modifier.size(19.dp)) {
    val c = PiksThemeColors.current
    Canvas(modifier = modifier) {
        val s = minOf(size.width, size.height) / 24f
        val shackle = Path().apply {
            moveTo(8.25f * s, 10.25f * s)
            lineTo(8.25f * s, 7.75f * s)
            cubicTo(8.25f * s, 5.68f * s, 9.93f * s, 4f * s, 12f * s, 4f * s)
            cubicTo(14.07f * s, 4f * s, 15.75f * s, 5.68f * s, 15.75f * s, 7.75f * s)
            lineTo(15.75f * s, 10.25f * s)
        }
        drawPath(shackle, color = c.warning, style = Stroke(width = 1.8f * s, cap = StrokeCap.Round))
        drawRoundRect(
            color = c.warning.copy(alpha = 0.18f),
            topLeft = Offset(4.75f * s, 10f * s),
            size = Size(14.5f * s, 10.5f * s),
            cornerRadius = CornerRadius(2.75f * s, 2.75f * s),
        )
        drawRoundRect(
            color = c.warning,
            topLeft = Offset(4.75f * s, 10f * s),
            size = Size(14.5f * s, 10.5f * s),
            cornerRadius = CornerRadius(2.75f * s, 2.75f * s),
            style = Stroke(width = 1.75f * s),
        )
        drawCircle(color = c.warning, radius = 1.45f * s, center = Offset(12f * s, 14.4f * s))
        drawLine(c.warning, Offset(12f * s, 15.6f * s), Offset(12f * s, 17.4f * s), 1.75f * s, StrokeCap.Round)
    }
}

/**
 * Ported from web frontend/src/components/Icons.tsx: IconDriveStorage
 */
@Composable
fun PiksIconDriveStorage(modifier: Modifier = Modifier.size(16.dp)) {
    val c = PiksThemeColors.current
    Canvas(modifier = modifier) {
        val s = minOf(size.width, size.height) / 24f
        val cloud = Path().apply {
            moveTo(6.8f * s, 18.5f * s)
            lineTo(17.4f * s, 18.5f * s)
            cubicTo(19.65f * s, 18.5f * s, 21.25f * s, 16.85f * s, 21.25f * s, 14.75f * s)
            cubicTo(21.25f * s, 12.75f * s, 19.75f * s, 11.15f * s, 17.8f * s, 10.95f * s)
            cubicTo(17.25f * s, 7.75f * s, 14.45f * s, 5.4f * s, 11.15f * s, 5.4f * s)
            cubicTo(7.7f * s, 5.4f * s, 4.85f * s, 8f * s, 4.55f * s, 11.35f * s)
            cubicTo(3.35f * s, 12f * s, 2.5f * s, 13.25f * s, 2.5f * s, 14.65f * s)
            cubicTo(2.5f * s, 16.85f * s, 4.35f * s, 18.5f * s, 6.8f * s, 18.5f * s)
            close()
        }
        drawPath(cloud, color = c.accent.copy(alpha = 0.16f))
        drawPath(cloud, color = c.accent, style = Stroke(width = 1.75f * s, join = StrokeJoin.Round))
        drawLine(c.accent, Offset(9.2f * s, 14.5f * s), Offset(14.8f * s, 14.5f * s), 1.7f * s, StrokeCap.Round)
    }
}

enum class EmptyStateKind {
    PHOTOS,
    FAVORITES,
    ALBUMS,
    TRASH,
    SEARCH,
}

/**
 * Editorial architectural empty-state artwork ported directly from web Icons.tsx: EmptyStateArtwork.
 */
@Composable
fun EmptyStateArtwork(
    kind: EmptyStateKind,
    modifier: Modifier = Modifier.size(112.dp),
) {
    val c = PiksThemeColors.current
    val glowColor = when (kind) {
        EmptyStateKind.FAVORITES -> Color(0xFFF43F5E)
        EmptyStateKind.ALBUMS -> Color(0xFF6366F1)
        EmptyStateKind.TRASH -> Color(0xFF94A3B8)
        EmptyStateKind.PHOTOS, EmptyStateKind.SEARCH -> c.accent
    }

    Box(modifier = modifier, contentAlignment = Alignment.Center) {
        Canvas(modifier = Modifier.size(112.dp)) {
            val s = minOf(size.width, size.height) / 112f

            // Subtle ambient glow circle
            drawCircle(
                color = glowColor.copy(alpha = if (c.isDark) 0.18f else 0.12f),
                radius = 38f * s,
                center = Offset(56f * s, 56f * s),
            )

            // Viewfinder corner ticks
            val tickStroke = Stroke(width = 1.5f * s, cap = StrokeCap.Round, join = StrokeJoin.Round)
            val ticks = Path().apply {
                moveTo(16f * s, 27f * s); lineTo(16f * s, 19f * s); quadraticTo(16f * s, 16f * s, 19f * s, 16f * s); lineTo(27f * s, 16f * s)
                moveTo(85f * s, 16f * s); lineTo(93f * s, 16f * s); quadraticTo(96f * s, 16f * s, 96f * s, 19f * s); lineTo(96f * s, 27f * s)
                moveTo(16f * s, 85f * s); lineTo(16f * s, 93f * s); quadraticTo(16f * s, 96f * s, 19f * s, 96f * s); lineTo(27f * s, 96f * s)
                moveTo(85f * s, 96f * s); lineTo(93f * s, 96f * s); quadraticTo(96f * s, 96f * s, 96f * s, 93f * s); lineTo(96f * s, 85f * s)
            }
            drawPath(ticks, color = c.borderStrong, style = tickStroke)

            // Rotated back architectural plate
            rotate(degrees = -6f, pivot = Offset(23f * s, 27f * s)) {
                drawRoundRect(
                    color = c.surfaceSubtle,
                    topLeft = Offset(23f * s, 27f * s),
                    size = Size(58f * s, 46f * s),
                    cornerRadius = CornerRadius(10f * s, 10f * s),
                )
                drawRoundRect(
                    color = c.borderStrong,
                    topLeft = Offset(23f * s, 27f * s),
                    size = Size(58f * s, 46f * s),
                    cornerRadius = CornerRadius(10f * s, 10f * s),
                    style = Stroke(width = 1.4f * s),
                )
            }

            // Primary elevated plate
            drawRoundRect(
                color = c.surfaceRaised,
                topLeft = Offset(30f * s, 31f * s),
                size = Size(60f * s, 48f * s),
                cornerRadius = CornerRadius(10f * s, 10f * s),
            )
            drawRoundRect(
                color = c.borderStrong,
                topLeft = Offset(30f * s, 31f * s),
                size = Size(60f * s, 48f * s),
                cornerRadius = CornerRadius(10f * s, 10f * s),
                style = Stroke(width = 1.5f * s),
            )

            when (kind) {
                EmptyStateKind.PHOTOS -> {
                    drawCircle(
                        color = Color(0xFFFBBF24).copy(alpha = 0.9f),
                        radius = 5f * s,
                        center = Offset(46.5f * s, 46.5f * s),
                    )
                    val mountain = Path().apply {
                        moveTo(35f * s, 72f * s)
                        lineTo(51.8f * s, 56.2f * s)
                        lineTo(61f * s, 63.8f * s)
                        lineTo(69f * s, 57.6f * s)
                        lineTo(85f * s, 71.5f * s)
                        lineTo(85f * s, 73.5f * s)
                        lineTo(35f * s, 73.5f * s)
                        close()
                    }
                    drawPath(mountain, color = c.accent.copy(alpha = 0.78f))
                }
                EmptyStateKind.FAVORITES -> {
                    val heart = Path().apply {
                        moveTo(60f * s, 67.5f * s)
                        cubicTo(60f * s, 67.5f * s, 46.5f * s, 59.5f * s, 46.5f * s, 50.8f * s)
                        cubicTo(46.5f * s, 46.7f * s, 49.7f * s, 43.5f * s, 53.6f * s, 43.5f * s)
                        cubicTo(56.1f * s, 43.5f * s, 58.3f * s, 44.8f * s, 60f * s, 46.8f * s)
                        cubicTo(61.7f * s, 44.8f * s, 63.9f * s, 43.5f * s, 66.4f * s, 43.5f * s)
                        cubicTo(70.3f * s, 43.5f * s, 73.5f * s, 46.7f * s, 73.5f * s, 50.8f * s)
                        cubicTo(73.5f * s, 59.5f * s, 60f * s, 67.5f * s, 60f * s, 67.5f * s)
                        close()
                    }
                    drawPath(heart, color = Color(0xFFF43F5E).copy(alpha = 0.85f))
                }
                EmptyStateKind.ALBUMS -> {
                    drawRoundRect(
                        color = c.accent.copy(alpha = 0.82f),
                        topLeft = Offset(40f * s, 41f * s),
                        size = Size(17f * s, 17f * s),
                        cornerRadius = CornerRadius(4f * s, 4f * s),
                    )
                    drawRoundRect(
                        color = Color(0xFF06B6D4).copy(alpha = 0.65f),
                        topLeft = Offset(61f * s, 41f * s),
                        size = Size(19f * s, 17f * s),
                        cornerRadius = CornerRadius(4f * s, 4f * s),
                    )
                    drawRoundRect(
                        color = c.borderStrong,
                        topLeft = Offset(40f * s, 63f * s),
                        size = Size(40f * s, 5f * s),
                        cornerRadius = CornerRadius(2.5f * s, 2.5f * s),
                    )
                }
                EmptyStateKind.TRASH -> {
                    drawRoundRect(
                        color = c.danger.copy(alpha = 0.82f),
                        topLeft = Offset(48f * s, 44f * s),
                        size = Size(24f * s, 3.6f * s),
                        cornerRadius = CornerRadius(1.8f * s, 1.8f * s),
                    )
                    val bin = Path().apply {
                        moveTo(51f * s, 49.5f * s)
                        lineTo(69f * s, 49.5f * s)
                        lineTo(67.4f * s, 65.5f * s)
                        quadraticTo(67f * s, 67.1f * s, 64.7f * s, 67.1f * s)
                        lineTo(55.3f * s, 67.1f * s)
                        quadraticTo(53f * s, 67.1f * s, 52.6f * s, 65.5f * s)
                        close()
                    }
                    drawPath(bin, color = c.muted.copy(alpha = 0.5f))
                }
                EmptyStateKind.SEARCH -> {
                    drawCircle(
                        color = c.accent.copy(alpha = 0.15f),
                        radius = 9.5f * s,
                        center = Offset(57f * s, 53f * s),
                    )
                    drawCircle(
                        color = c.accent,
                        radius = 9.5f * s,
                        center = Offset(57f * s, 53f * s),
                        style = Stroke(width = 2.4f * s),
                    )
                    drawLine(
                        color = c.accent,
                        start = Offset(64f * s, 60f * s),
                        end = Offset(71f * s, 67f * s),
                        strokeWidth = 2.8f * s,
                        cap = StrokeCap.Round,
                    )
                }
            }
        }
    }
}
