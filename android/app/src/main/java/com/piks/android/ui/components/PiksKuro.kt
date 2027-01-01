package com.piks.android.ui.components

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.unit.dp

/** Kuro, the doomlabs cat. One drawing in a 120-unit space, shared by the storage offer and the Settings footer. */
object PiksKuro {
    private val Ink = Color(0xFF1E2030)
    private val Face = Color(0xFFF6F2EA)
    private val Ear = Color(0xFF282B42)
    private val EarInner = Color(0xFFE87A90)
    private val Cheek = Color(0xFFF29EB0)
    private val Eye = Color(0xFF9E1428)

    /** Head and paws looking over a ledge. The ledge is the bottom edge of the image. */
    val Peeking: ImageVector by lazy {
        ImageVector.Builder("KuroPeeking", 76.dp, 65.dp, viewportWidth = 94f, viewportHeight = 80f)
            .addGroup(translationX = -6f, translationY = -15f)
            .head(earOutline = Ink, earOutlineWidth = 3.2f, mouthDy = -1f)
            .shape("M17 100V92a8.5 8.5 0 0 1 17 0V100Z", fill = Face, stroke = Ink, strokeWidth = 3.4f)
            .shape("M72 100V92a8.5 8.5 0 0 1 17 0V100Z", fill = Face, stroke = Ink, strokeWidth = 3.4f)
            .clearGroup()
            .build()
    }

    /**
     * The one-color doomlabs mark, without a background: `doomlabs-mark-mono.svg` from the website, cropped to
     * the drawing. Tint it where it is used.
     */
    val DoomlabsMark: ImageVector by lazy {
        val black = Color.Black
        ImageVector.Builder("DoomlabsMark", 44.dp, 44.dp, viewportWidth = 106f, viewportHeight = 106f)
            .addGroup(translationX = -11.1f, translationY = -8.5f)
            .shape("M88 83Q105 81 105 64", stroke = black, strokeWidth = 6f)
            .shape("M105 51L113.5 65.5L105 62.5L96.5 65.5Z", fill = black)
            .shape("M17 22C29 23 38 30 43 40L18 55C14 44 14 31 17 22Z", fill = black)
            .shape("M89 22C77 23 68 30 63 40L88 55C92 44 92 31 89 22Z", fill = black)
            .shape(
                ellipse(53f, 69f, 39f, 32f) + ellipse(36.5f, 68f, 8.6f, 10.2f) + ellipse(69.5f, 68f, 8.6f, 10.2f),
                fill = black,
                fillType = PathFillType.EvenOdd,
            )
            .clearGroup()
            .build()
    }

    private fun ImageVector.Builder.head(
        earOutline: Color,
        earOutlineWidth: Float,
        mouthDy: Float,
    ): ImageVector.Builder {
        shape("M17 22C29 23 38 30 43 40L18 55C14 44 14 31 17 22Z", fill = Ear, stroke = earOutline, strokeWidth = earOutlineWidth)
        shape("M89 22C77 23 68 30 63 40L88 55C92 44 92 31 89 22Z", fill = Ear, stroke = earOutline, strokeWidth = earOutlineWidth)
        shape("M21 29C28 30 34 35 37 41L22 48C20 42 20 35 21 29Z", fill = EarInner)
        shape("M85 29C78 30 72 35 69 41L84 48C86 42 86 35 85 29Z", fill = EarInner)
        shape(ellipse(53f, 69f, 39f, 32f), fill = Face, stroke = Ink, strokeWidth = 3.6f)
        shape(ellipse(24f, 78f, 6.2f, 3.6f), fill = Cheek)
        shape(ellipse(82f, 78f, 6.2f, 3.6f), fill = Cheek)
        for (x in listOf(36.5f, 69.5f)) {
            shape(ellipse(x, 68f, 8.8f, 10.4f), fill = Eye)
            shape(ellipse(x - 3.3f, 64f, 3.3f, 3.3f), fill = Color.White)
            shape(ellipse(x + 2.5f, 72f, 1.5f, 1.5f), fill = Color.White)
        }
        addGroup(translationY = mouthDy)
        shape("M44 78Q48.5 83 53 78.5Q57.5 83 62 78", stroke = Ink, strokeWidth = 3.4f)
        shape("M56.6 80.5L59 86.4L61.4 79.5Z", fill = Color.White, stroke = Ink, strokeWidth = 1.3f)
        return clearGroup()
    }

    private fun ImageVector.Builder.shape(
        pathData: String,
        fill: Color? = null,
        stroke: Color? = null,
        strokeWidth: Float = 0f,
        fillType: PathFillType = PathFillType.NonZero,
    ): ImageVector.Builder = addPath(
        pathData = addPathNodes(pathData),
        pathFillType = fillType,
        fill = fill?.let { SolidColor(it) },
        stroke = stroke?.let { SolidColor(it) },
        strokeLineWidth = strokeWidth,
        strokeLineCap = StrokeCap.Round,
        strokeLineJoin = StrokeJoin.Round,
    )

    private fun ellipse(cx: Float, cy: Float, rx: Float, ry: Float): String =
        "M${cx - rx} ${cy}a$rx $ry 0 1 0 ${rx * 2} 0a$rx $ry 0 1 0 ${-rx * 2} 0Z"
}
