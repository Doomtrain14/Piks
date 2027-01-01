package com.piks.android.ui.components

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathMeasure
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.graphics.vector.VectorPath
import androidx.compose.ui.res.vectorResource
import androidx.compose.ui.unit.dp
import com.piks.android.R
import com.piks.android.ui.theme.PiksThemeColors
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** The Piks logo: the bare outline, without a background. Only the launcher icon puts it on a solid color. */
@Composable
fun PiksLogo(modifier: Modifier = Modifier.size(36.dp)) {
    val mark = rememberPiksMark()
    val color = piksMarkColor()
    Canvas(modifier = modifier) { drawMark(mark, color) }
}

/** Splash and sign-in logo: one line draws the photo and runs out into the tail, then the tip and the sun pop in. */
@Composable
fun AnimatedPiksLogo(
    modifier: Modifier = Modifier.size(64.dp),
    continuousPulse: Boolean = false,
) {
    val mark = rememberPiksMark()
    val color = piksMarkColor()
    val line = remember { Animatable(0f) }
    val sun = remember { Animatable(0f) }
    val tip = remember { Animatable(0f) }

    LaunchedEffect(Unit) {
        val pop = spring<Float>(dampingRatio = Spring.DampingRatioMediumBouncy, stiffness = Spring.StiffnessMediumLow)
        launch { line.animateTo(1f, tween(900, easing = FastOutSlowInEasing)) }
        delay(480)
        launch { sun.animateTo(1f, pop) }
        delay(300)
        tip.animateTo(1f, pop)
    }

    val breatheScale = if (continuousPulse) {
        val infinite = rememberInfiniteTransition(label = "piksBreathe")
        val v by infinite.animateFloat(
            initialValue = 0.985f,
            targetValue = 1.025f,
            animationSpec = infiniteRepeatable(
                animation = tween(1050, easing = FastOutSlowInEasing),
                repeatMode = RepeatMode.Reverse,
            ),
            label = "breatheScale",
        )
        v
    } else {
        1f
    }

    Canvas(
        modifier = modifier.graphicsLayer {
            scaleX = breatheScale
            scaleY = breatheScale
        },
    ) {
        drawMark(mark, color, lineTo = line.value, tipScale = tip.value, sunScale = sun.value)
    }
}

/** App Lock logo. On unlock it swells a little, then the line slips away through the tail. */
@Composable
fun PiksLogoTransformOut(
    transformingOut: Boolean,
    modifier: Modifier = Modifier.size(64.dp),
) {
    val mark = rememberPiksMark()
    val color = piksMarkColor()
    val gone = remember { Animatable(0f) }
    val sun = remember { Animatable(1f) }
    val scale = remember { Animatable(1f) }
    val logoAlpha = remember { Animatable(1f) }

    LaunchedEffect(transformingOut) {
        if (!transformingOut) {
            gone.snapTo(0f)
            sun.snapTo(1f)
            scale.snapTo(1f)
            logoAlpha.snapTo(1f)
            return@LaunchedEffect
        }
        scale.animateTo(1.12f, tween(95, easing = FastOutSlowInEasing))
        launch { gone.animateTo(1f, tween(390, easing = FastOutSlowInEasing)) }
        launch { sun.animateTo(0f, tween(240, easing = FastOutSlowInEasing)) }
        launch { scale.animateTo(1.32f, tween(440, easing = FastOutSlowInEasing)) }
        delay(200)
        logoAlpha.animateTo(0f, tween(260, easing = FastOutSlowInEasing))
    }

    Canvas(
        modifier = modifier.graphicsLayer {
            alpha = logoAlpha.value.coerceIn(0f, 1f)
            scaleX = scale.value
            scaleY = scale.value
        },
    ) {
        drawMark(mark, color, lineFrom = gone.value, sunScale = sun.value)
    }
}

/** Shown while uploads and other background work run: a bright stretch keeps running along the faded line. */
@Composable
fun UploadingPiksLogo(
    modifier: Modifier = Modifier.size(28.dp),
) {
    val mark = rememberPiksMark()
    val color = piksMarkColor()
    val infinite = rememberInfiniteTransition(label = "piksUploadLoop")
    val phase by infinite.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1800, easing = LinearEasing),
            repeatMode = RepeatMode.Restart,
        ),
        label = "uploadLinePhase",
    )

    Box(modifier = modifier) {
        Canvas(modifier = Modifier.matchParentSize().alpha(0.35f)) { drawMark(mark, color) }
        Canvas(modifier = Modifier.matchParentSize()) {
            val runner = 0.34f
            val head = phase * (1f + runner)
            val onTip = ((head - 0.94f) / 0.1f).coerceIn(0f, 1f) * ((1f + runner - head) / 0.2f).coerceIn(0f, 1f)
            drawMark(mark, color, lineFrom = head - runner, lineTo = head, tipScale = onTip, sunScale = 0f)
        }
    }
}

/** Crimson like the doomlabs site, which also uses the lighter one in dark mode. */
@Composable
private fun piksMarkColor(): Color =
    if (PiksThemeColors.current.isDark) Color(0xFFFF4A68) else Color(0xFFC41E38)

/** The parts of `ic_piks_mark`, so the animations can draw the very same artwork piece by piece. */
private class PiksMark(vector: ImageVector) {
    val size = vector.viewportWidth
    private val parts = vector.root.filterIsInstance<VectorPath>()
    private val line = parts[0].toPath()
    val lineWidth = parts[0].strokeLineWidth
    val tip = parts[1].toPath()
    val tipOutline = parts[1].strokeLineWidth
    val sun = parts[2].toPath()

    private val measure = PathMeasure().apply { setPath(line, false) }

    /** Where the tail tip sits on the line. */
    val tailEnd: Offset = measure.getPosition(0f)

    /** Part of the line, from the hill (0) to the tail tip (1). */
    fun line(from: Float, to: Float): Path {
        if (from <= 0f && to >= 1f) return line
        return Path().also { measure.getSegment((1f - to) * measure.length, (1f - from) * measure.length, it) }
    }

    private fun VectorPath.toPath() = PathParser().addPathNodes(pathData).toPath()
}

@Composable
private fun rememberPiksMark(): PiksMark {
    val vector = ImageVector.vectorResource(R.drawable.ic_piks_mark)
    return remember(vector) { PiksMark(vector) }
}

private fun DrawScope.drawMark(
    mark: PiksMark,
    color: Color,
    lineFrom: Float = 0f,
    lineTo: Float = 1f,
    tipScale: Float = 1f,
    sunScale: Float = 1f,
) {
    val from = lineFrom.coerceIn(0f, 1f)
    val to = lineTo.coerceIn(0f, 1f)
    scale(size.minDimension / mark.size, pivot = Offset.Zero) {
        if (to > from) {
            drawPath(mark.line(from, to), color, style = Stroke(mark.lineWidth, cap = StrokeCap.Round, join = StrokeJoin.Round))
        }
        if (tipScale > 0f) {
            scale(tipScale, pivot = mark.tailEnd) {
                drawPath(mark.tip, color)
                drawPath(mark.tip, color, style = Stroke(mark.tipOutline, join = StrokeJoin.Round))
            }
        }
        if (sunScale > 0f) {
            scale(sunScale, pivot = mark.sun.getBounds().center) { drawPath(mark.sun, color) }
        }
    }
}
