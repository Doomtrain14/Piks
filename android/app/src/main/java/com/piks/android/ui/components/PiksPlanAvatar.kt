package com.piks.android.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import com.piks.android.data.PiksCloudPlan
import com.piks.android.ui.theme.OutfitFontFamily
import com.piks.android.ui.theme.PiksThemeColors

/** Brand colors of a paid plan. */
data class PiksPlanColors(val ringLight: Color, val ringDark: Color, val pill: Color, val onPill: Color)

fun piksPlanColors(planId: String): PiksPlanColors = when (planId) {
    "starter" -> PiksPlanColors(Color(0xFF0E7490), Color(0xFF2FB0CF), Color(0xFF0E7490), Color.White)
    "plus" -> PiksPlanColors(Color(0xFF2979FF), Color(0xFF5B9BFF), Color(0xFF1F66E0), Color.White)
    "pro" -> PiksPlanColors(Color(0xFF6366F1), Color(0xFF8F91FA), Color(0xFF5457E0), Color.White)
    "proplus" -> PiksPlanColors(Color(0xFF059669), Color(0xFF2BC08C), Color(0xFF047857), Color.White)
    else -> PiksPlanColors(Color(0xFFF59E0B), Color(0xFFFBB732), Color(0xFFF59E0B), Color(0xFF1E2030))
}

/** Ring and badge proportions, in units of a photo that is 51 wide. */
private object PlanAvatarSpec {
    const val PHOTO = 51f
    const val RING_OUTER = 62.2f
    const val RING_STROKE = 3.2f
    const val HEIGHT_WITH_BADGE = 70.1f
    const val BADGE_HEIGHT = 15f
    const val BADGE_OUTLINE = 2f
    const val BADGE_PADDING = 5f
    const val BADGE_TEXT = 11f
}

/** Photo size that makes the ring's outer edge exactly [outerSize] wide. */
fun planAvatarPhotoSize(outerSize: Dp): Dp = outerSize * (PlanAvatarSpec.PHOTO / PlanAvatarSpec.RING_OUTER)

/**
 * A round profile photo inside its paid plan's ring, optionally with the plan name on the bottom edge.
 * Without a plan this is just the photo. [cutoutColor] is the background behind the avatar. It outlines the badge so the badge looks cut out of the ring.
 */
@Composable
fun PiksPlanAvatar(
    plan: PiksCloudPlan?,
    displayName: String,
    photoSize: Dp,
    showBadge: Boolean,
    cutoutColor: Color,
    photo: @Composable () -> Unit,
) {
    if (plan == null) {
        photo()
        return
    }
    val colors = piksPlanColors(plan.id)
    val unit = photoSize / PlanAvatarSpec.PHOTO
    val ringSize = unit * PlanAvatarSpec.RING_OUTER
    Box(
        modifier = Modifier
            .size(width = ringSize, height = if (showBadge) unit * PlanAvatarSpec.HEIGHT_WITH_BADGE else ringSize)
            .clearAndSetSemantics { contentDescription = "$displayName, ${plan.name} plan" },
        contentAlignment = Alignment.TopCenter,
    ) {
        Box(
            modifier = Modifier
                .size(ringSize)
                .border(
                    width = unit * PlanAvatarSpec.RING_STROKE,
                    color = if (PiksThemeColors.current.isDark) colors.ringDark else colors.ringLight,
                    shape = CircleShape,
                ),
            contentAlignment = Alignment.Center,
        ) {
            photo()
        }
        if (showBadge) {
            // Part of the picture, so it keeps its size when the system text size grows
            val textSize = with(LocalDensity.current) { (unit * PlanAvatarSpec.BADGE_TEXT).toSp() }
            Box(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .background(cutoutColor, CircleShape)
                    .padding(unit * PlanAvatarSpec.BADGE_OUTLINE)
                    .height(unit * PlanAvatarSpec.BADGE_HEIGHT)
                    .background(colors.pill, CircleShape)
                    .padding(horizontal = unit * PlanAvatarSpec.BADGE_PADDING),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    text = plan.name,
                    color = colors.onPill,
                    maxLines = 1,
                    softWrap = false,
                    style = TextStyle(
                        fontFamily = OutfitFontFamily,
                        fontWeight = FontWeight.Bold,
                        fontSize = textSize,
                        lineHeight = textSize,
                        platformStyle = PlatformTextStyle(includeFontPadding = false),
                    ),
                )
            }
        }
    }
}
