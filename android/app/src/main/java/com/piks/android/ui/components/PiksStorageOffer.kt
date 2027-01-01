package com.piks.android.ui.components

import androidx.compose.foundation.Image
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.text.InlineTextContent
import androidx.compose.foundation.text.appendInlineContent
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.KeyboardArrowRight
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.Placeholder
import androidx.compose.ui.text.PlaceholderVerticalAlign
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.piks.android.data.PiksCloudPlan
import com.piks.android.ui.theme.PiksThemeColors

/**
 * Kuro offering the next plan up. Goes last in the storage box, edge to edge with no padding below it, so he peeks
 * up from the box's bottom edge. The box clips him with its rounded corners.
 */
@Composable
fun PiksStorageOffer(
    plan: PiksCloudPlan,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val c = PiksThemeColors.current
    val headline = "Kuro wants more room."
    val offer = "${plan.storageLabel} for ${plan.monthlyPrice} a month"
    Row(
        modifier = modifier
            .fillMaxWidth()
            .clickable(onClickLabel = "See plans", role = Role.Button, onClick = onClick)
            .clearAndSetSemantics { contentDescription = "$headline $offer" }
            .padding(start = 12.dp, end = 18.dp),
        verticalAlignment = Alignment.Bottom,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Column(
            modifier = Modifier
                .weight(1f)
                .padding(top = 10.dp, bottom = 12.dp),
            verticalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            Text(
                text = headline,
                style = MaterialTheme.typography.labelMedium,
                color = c.ink,
                fontWeight = FontWeight.SemiBold,
            )
            // The chevron is part of the text, so it follows the last word when the line wraps
            Text(
                text = buildAnnotatedString {
                    append("$offer\u00A0")
                    appendInlineContent("chevron", "\u203A")
                },
                inlineContent = mapOf(
                    "chevron" to InlineTextContent(Placeholder(13.sp, 16.sp, PlaceholderVerticalAlign.TextCenter)) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Outlined.KeyboardArrowRight,
                            contentDescription = null,
                            tint = c.accentInk,
                            modifier = Modifier.fillMaxSize(),
                        )
                    },
                ),
                style = MaterialTheme.typography.labelMedium,
                color = c.accentInk,
                fontWeight = FontWeight.Medium,
            )
        }
        Image(
            imageVector = PiksKuro.Peeking,
            contentDescription = null,
            modifier = Modifier
                .padding(top = 10.dp)
                .size(width = 76.dp, height = 65.dp),
        )
    }
}
