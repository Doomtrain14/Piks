package com.piks.android.ui.components

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.Bolt
import androidx.compose.material.icons.outlined.Cloud
import androidx.compose.material.icons.outlined.CloudUpload
import androidx.compose.material.icons.outlined.Shield
import androidx.compose.material.icons.outlined.WorkspacePremium
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.piks.android.data.PiksCloudPlans
import com.piks.android.data.api.SetupStatusResponse
import com.piks.android.data.api.UserProfile
import com.piks.android.ui.theme.PiksThemeColors

private fun planIcon(planId: String): ImageVector = when (planId) {
    "starter" -> Icons.Outlined.Cloud
    "plus" -> Icons.Outlined.CloudUpload
    "pro" -> Icons.Outlined.AutoAwesome
    "proplus" -> Icons.Outlined.Bolt
    else -> Icons.Outlined.WorkspacePremium
}

/** The Piks Cloud plans page, opened from Settings and from the storage offer in the profile menu. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PiksCloudPlansSheet(
    user: UserProfile,
    defaultFreeQuotaBytes: Long,
    onDismiss: () -> Unit,
) {
    val c = PiksThemeColors.current
    var cloudBillingYearly by remember { mutableStateOf(false) }
    val currentTier = user.subscriptionTier.lowercase()
    val effectiveGrantedBytes = PiksCloudPlans.resolvedAdminGrantedQuotaBytes(
        tier = user.subscriptionTier,
        isAdmin = user.isAdmin,
        quotaBytes = user.quotaBytes,
        adminGrantedQuotaBytes = user.adminGrantedQuotaBytes,
        defaultFreeQuotaBytes = defaultFreeQuotaBytes,
    )
    val freeQuotaLabel = SetupStatusResponse.formatCompactQuota(defaultFreeQuotaBytes)
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = c.surface,
        contentColor = c.ink,
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text("Piks Cloud Storage Plans", style = MaterialTheme.typography.titleLarge, color = c.ink)
            PiksCloudPlansHeroGraphic()
            Text(
                text = "All plans include end-to-end zero-knowledge encryption, shared albums, and access on iOS, Android & Web.",
                style = MaterialTheme.typography.bodySmall,
                color = c.muted,
            )

            PiksSegmentedBar(
                options = listOf(false to "Monthly", true to "Yearly · 2 mos free"),
                selected = cloudBillingYearly,
                onSelect = { cloudBillingYearly = it },
                equalWidth = true,
                modifier = Modifier.fillMaxWidth(),
            )

            if (user.isAdmin) {
                val adminCap = if (user.quotaBytes > 0L) {
                    SetupStatusResponse.formatCompactQuota(user.quotaBytes)
                } else {
                    "Unlimited Storage"
                }
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(10.dp))
                        .background(c.accentSoft)
                        .border(1.5.dp, c.accent, RoundedCornerShape(10.dp))
                        .padding(12.dp),
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text("Admin · $adminCap", style = MaterialTheme.typography.titleSmall, color = c.ink)
                            Text("ADMIN", style = MaterialTheme.typography.labelSmall, color = c.accentInk, fontWeight = FontWeight.Bold)
                        }
                        Text(
                            "Administrator account — full cloud storage managed directly on your server.",
                            style = MaterialTheme.typography.bodySmall,
                            color = c.muted,
                        )
                    }
                }
            } else if (effectiveGrantedBytes != null) {
                val grantLabel = if (effectiveGrantedBytes == 0L) {
                    "Unlimited"
                } else {
                    SetupStatusResponse.formatCompactQuota(effectiveGrantedBytes)
                }
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(10.dp))
                        .background(c.successSoft)
                        .border(1.5.dp, c.success.copy(alpha = 0.45f), RoundedCornerShape(10.dp))
                        .padding(12.dp),
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text("Free Grant · $grantLabel", style = MaterialTheme.typography.titleSmall, color = c.ink)
                            Text("GRANTED", style = MaterialTheme.typography.labelSmall, color = c.success, fontWeight = FontWeight.Bold)
                        }
                        Text(
                            text = if (effectiveGrantedBytes == 0L) {
                                "You were granted unlimited storage for free. You can still upgrade to a paid plan anytime."
                            } else {
                                "You were granted $grantLabel for free. You can still upgrade to a paid plan anytime."
                            },
                            style = MaterialTheme.typography.bodySmall,
                            color = c.muted,
                        )
                    }
                }
            } else {
                val isFreeCurrent = currentTier == "free"
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(10.dp))
                        .background(if (isFreeCurrent) c.accentSoft else c.surfaceSubtle)
                        .border(
                            width = if (isFreeCurrent) 1.5.dp else 1.dp,
                            color = if (isFreeCurrent) c.accent else c.border,
                            shape = RoundedCornerShape(10.dp),
                        )
                        .padding(12.dp),
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text("Free · $freeQuotaLabel", style = MaterialTheme.typography.titleSmall, color = c.ink)
                            if (isFreeCurrent) {
                                Text("CURRENT", style = MaterialTheme.typography.labelSmall, color = c.accent, fontWeight = FontWeight.Bold)
                            }
                        }
                        Text("$0 · Included with Piks Cloud sign-up", style = MaterialTheme.typography.bodySmall, color = c.muted)
                    }
                }
            }

            PiksCloudPlans.paid.forEach { tier ->
                val accentColor = piksPlanColors(tier.id).ringLight
                val isCurrent = !user.isAdmin && currentTier == tier.id
                val priceText = if (cloudBillingYearly) "${tier.yearlyPrice} / yr" else "${tier.monthlyPrice} / mo"
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(if (isCurrent) c.accentSoft else c.surfaceSubtle)
                        .border(
                            width = if (isCurrent || tier.recommended) 1.5.dp else 1.dp,
                            color = if (isCurrent) c.accent else if (tier.recommended) accentColor.copy(alpha = 0.75f) else c.border,
                            shape = RoundedCornerShape(14.dp),
                        )
                        .padding(14.dp),
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Box(
                            modifier = Modifier
                                .size(38.dp)
                                .clip(RoundedCornerShape(10.dp))
                                .background(
                                    Brush.linearGradient(
                                        colors = listOf(accentColor, accentColor.copy(alpha = 0.68f)),
                                    ),
                                ),
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(planIcon(tier.id), contentDescription = null, tint = Color.White, modifier = Modifier.size(20.dp))
                        }
                        Column(
                            modifier = Modifier.weight(1f),
                            verticalArrangement = Arrangement.spacedBy(2.dp),
                        ) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                Text(tier.title, style = MaterialTheme.typography.titleSmall, color = c.ink)
                                if (tier.recommended && !isCurrent) {
                                    Box(
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(999.dp))
                                            .background(accentColor)
                                            .padding(horizontal = 7.dp, vertical = 2.dp),
                                    ) {
                                        Text(
                                            "BEST VALUE",
                                            style = MaterialTheme.typography.labelSmall,
                                            color = Color.White,
                                            fontWeight = FontWeight.Bold,
                                        )
                                    }
                                }
                            }
                            Text(tier.tagline, style = MaterialTheme.typography.bodySmall, color = c.muted)
                        }
                        if (isCurrent) {
                            SettingsStatusBadge("CURRENT", c.accentInk, c.accentSoft)
                        } else {
                            AnimatedContent(
                                targetState = priceText,
                                transitionSpec = { fadeIn(tween(200)) togetherWith fadeOut(tween(150)) },
                                label = "tier_price",
                            ) { shown ->
                                Text(shown, style = MaterialTheme.typography.labelLarge, color = c.ink, fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                }
            }
            Text(
                text = "In-app subscription upgrades are live on iOS App Store; Google Play Billing coming soon.",
                style = MaterialTheme.typography.labelSmall,
                color = c.subtle,
            )
            PiksLegalLinks()
            Spacer(Modifier.height(2.dp))
        }
    }
}

/** Animated editorial hero illustration for the Piks Cloud Plans modal (matches iOS 1:1). */
@Composable
private fun PiksCloudPlansHeroGraphic() {
    val c = PiksThemeColors.current
    val transition = rememberInfiniteTransition(label = "cloud_hero")
    val floatOffset by transition.animateFloat(
        initialValue = -4f,
        targetValue = 4f,
        animationSpec = infiniteRepeatable(
            animation = tween(2500, easing = FastOutSlowInEasing),
            repeatMode = RepeatMode.Reverse,
        ),
        label = "float",
    )
    val pulseScale by transition.animateFloat(
        initialValue = 0.92f,
        targetValue = 1.08f,
        animationSpec = infiniteRepeatable(
            animation = tween(2100, easing = FastOutSlowInEasing),
            repeatMode = RepeatMode.Reverse,
        ),
        label = "pulse",
    )
    val sparkleAlpha by transition.animateFloat(
        initialValue = 0.45f,
        targetValue = 1.0f,
        animationSpec = infiniteRepeatable(
            animation = tween(1800, easing = FastOutSlowInEasing),
            repeatMode = RepeatMode.Reverse,
        ),
        label = "sparkle",
    )

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(140.dp)
            .clip(RoundedCornerShape(18.dp))
            .background(
                Brush.linearGradient(
                    colors = listOf(
                        Color(0xFF2979FF).copy(alpha = if (c.isDark) 0.34f else 0.18f),
                        Color(0xFF6366F1).copy(alpha = if (c.isDark) 0.28f else 0.14f),
                        c.surfaceRaised,
                    ),
                ),
            )
            .border(1.dp, c.accent.copy(alpha = 0.28f), RoundedCornerShape(18.dp)),
        contentAlignment = Alignment.Center,
    ) {
        Box(
            modifier = Modifier
                .size(152.dp)
                .scale(pulseScale)
                .clip(CircleShape)
                .border(1.2.dp, c.accent.copy(alpha = 0.22f), CircleShape),
        )
        Box(
            modifier = Modifier
                .size(112.dp)
                .scale(pulseScale)
                .clip(CircleShape)
                .border(1.dp, Color(0xFF6366F1).copy(alpha = 0.18f), CircleShape),
        )
        Icon(
            Icons.Outlined.AutoAwesome,
            contentDescription = null,
            tint = Color(0xFF60A5FA),
            modifier = Modifier
                .offset(x = (-78).dp, y = (-26 + floatOffset).dp)
                .size(16.dp)
                .alpha(sparkleAlpha),
        )
        Icon(
            Icons.Outlined.AutoAwesome,
            contentDescription = null,
            tint = Color(0xFFA78BFA),
            modifier = Modifier
                .offset(x = 80.dp, y = (-30 - floatOffset).dp)
                .size(18.dp)
                .alpha(1.45f - sparkleAlpha),
        )
        Icon(
            Icons.Outlined.Shield,
            contentDescription = null,
            tint = Color(0xFF10B981),
            modifier = Modifier
                .offset(x = 74.dp, y = (24 + floatOffset * 0.6f).dp)
                .size(16.dp),
        )

        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Box(
                modifier = Modifier.offset(y = floatOffset.dp),
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    Icons.Outlined.Cloud,
                    contentDescription = null,
                    tint = if (c.isDark) Color.White.copy(alpha = 0.16f) else c.accent.copy(alpha = 0.20f),
                    modifier = Modifier.size(78.dp),
                )
                PiksLogo(modifier = Modifier.offset(y = 3.dp).size(30.dp))
            }
            Text(
                text = "Private Zero-Knowledge Cloud",
                style = MaterialTheme.typography.titleSmall,
                color = c.ink,
                fontWeight = FontWeight.Bold,
            )
        }
    }
}
