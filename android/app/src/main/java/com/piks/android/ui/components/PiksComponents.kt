package com.piks.android.ui.components

import android.view.HapticFeedbackConstants
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Visibility
import androidx.compose.material.icons.outlined.VisibilityOff
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import kotlin.math.roundToInt
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.piks.android.ui.theme.PiksThemeColors

/** Unified compact height shared across text fields, buttons, segmented bars, and adjacent controls. */
val PiksControlHeight: Dp = 42.dp

/** Exact password bullet matching iOS/Web's bold rounded dot mask. */
private val PiksPasswordTransformation = PasswordVisualTransformation(mask = '\u25CF')

@Composable
fun PiksSurfaceCard(
    modifier: Modifier = Modifier,
    padding: Dp = 16.dp,
    content: @Composable () -> Unit,
) {
    val c = PiksThemeColors.current
    Surface(
        modifier = modifier,
        color = c.surface,
        shape = RoundedCornerShape(8.dp),
        border = BorderStroke(1.dp, c.border),
        shadowElevation = if (c.isDark) 0.dp else 1.dp,
    ) {
        Box(modifier = Modifier.padding(padding)) {
            content()
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun <T> PiksSegmentedBar(
    options: List<Pair<T, String>>,
    selected: T,
    onSelect: (T) -> Unit,
    modifier: Modifier = Modifier,
    accentSelectedFor: T? = null,
    equalWidth: Boolean = false,
) {
    val c = PiksThemeColors.current
    SingleChoiceSegmentedButtonRow(
        modifier = modifier.height(PiksControlHeight),
    ) {
        options.forEachIndexed { index, (value, label) ->
            val active = value == selected
            val isSuccessAccent = active && accentSelectedFor != null && value == accentSelectedFor
            SegmentedButton(
                selected = active,
                onClick = { onSelect(value) },
                shape = SegmentedButtonDefaults.itemShape(
                    index = index,
                    count = options.size,
                    baseShape = RoundedCornerShape(8.dp),
                ),
                icon = {},
                colors = SegmentedButtonDefaults.colors(
                    activeContainerColor = if (isSuccessAccent) c.successSoft else c.accentSoft,
                    activeContentColor = if (isSuccessAccent) c.success else c.accentInk,
                    activeBorderColor = if (isSuccessAccent) c.success.copy(alpha = 0.4f) else c.accent.copy(alpha = 0.45f),
                    inactiveContainerColor = c.surfaceSubtle,
                    inactiveContentColor = c.muted,
                    inactiveBorderColor = c.border,
                ),
            ) {
                Text(
                    text = label,
                    style = MaterialTheme.typography.labelMedium,
                    fontWeight = if (active) FontWeight.SemiBold else FontWeight.Medium,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }
    }
}

@Composable
fun PiksTextField(
    value: String,
    onValueChange: (String) -> Unit,
    label: String = "",
    modifier: Modifier = Modifier,
    placeholder: String = "",
    isPassword: Boolean = false,
    singleLine: Boolean = true,
    enabled: Boolean = true,
    supportingText: String? = null,
    keyboardOptions: KeyboardOptions = KeyboardOptions.Default,
    keyboardActions: KeyboardActions = KeyboardActions.Default,
) {
    val c = PiksThemeColors.current
    var showPassword by remember { mutableStateOf(false) }
    val maskedPassword = isPassword && !showPassword

    OutlinedTextField(
        value = value,
        onValueChange = onValueChange,
        modifier = modifier.fillMaxWidth(),
        enabled = enabled,
        singleLine = singleLine,
        minLines = if (singleLine) 1 else 3,
        label = if (label.isNotEmpty()) {
            { Text(label, style = MaterialTheme.typography.labelMedium) }
        } else {
            null
        },
        placeholder = if (placeholder.isNotEmpty()) {
            {
                Text(
                    text = placeholder,
                    style = MaterialTheme.typography.bodyMedium,
                    maxLines = if (singleLine) 1 else Int.MAX_VALUE,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        } else {
            null
        },
        supportingText = if (!supportingText.isNullOrBlank()) {
            { Text(supportingText, style = MaterialTheme.typography.bodySmall, color = c.subtle) }
        } else {
            null
        },
        trailingIcon = if (isPassword) {
            {
                IconButton(
                    onClick = { showPassword = !showPassword },
                    enabled = enabled,
                ) {
                    Icon(
                        imageVector = if (showPassword) Icons.Outlined.VisibilityOff else Icons.Outlined.Visibility,
                        contentDescription = if (showPassword) "Hide password" else "Show password",
                        tint = c.subtle,
                        modifier = Modifier.size(18.dp),
                    )
                }
            }
        } else {
            null
        },
        visualTransformation = if (maskedPassword) {
            PiksPasswordTransformation
        } else {
            VisualTransformation.None
        },
        keyboardOptions = keyboardOptions,
        keyboardActions = keyboardActions,
        shape = RoundedCornerShape(10.dp),
        textStyle = MaterialTheme.typography.bodyMedium.copy(color = c.ink),
        colors = OutlinedTextFieldDefaults.colors(
            focusedBorderColor = c.accent,
            unfocusedBorderColor = c.borderStrong,
            focusedContainerColor = c.surface,
            unfocusedContainerColor = c.surfaceSubtle.copy(alpha = 0.65f),
            focusedLabelColor = c.accent,
            unfocusedLabelColor = c.muted,
            focusedPlaceholderColor = c.subtle,
            unfocusedPlaceholderColor = c.subtle,
            cursorColor = c.accent,
        ),
    )
}

@Composable
fun PiksPrimaryButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    loading: Boolean = false,
    danger: Boolean = false,
) {
    val c = PiksThemeColors.current
    Button(
        onClick = onClick,
        enabled = enabled && !loading,
        modifier = modifier.toastsAvoid().height(PiksControlHeight),
        shape = RoundedCornerShape(6.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = if (danger) c.danger else c.accent,
            contentColor = Color.White,
        ),
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 0.dp),
    ) {
        if (loading) {
            CircularProgressIndicator(
                modifier = Modifier.size(16.dp),
                strokeWidth = 2.dp,
                color = Color.White,
            )
            Spacer(Modifier.width(8.dp))
        }
        Text(
            text = text,
            style = MaterialTheme.typography.labelLarge,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
fun PiksSecondaryButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    danger: Boolean = false,
) {
    val c = PiksThemeColors.current
    OutlinedButton(
        onClick = onClick,
        enabled = enabled,
        modifier = modifier.toastsAvoid().height(PiksControlHeight),
        shape = RoundedCornerShape(6.dp),
        border = BorderStroke(1.dp, if (danger) c.danger.copy(alpha = 0.35f) else c.borderStrong),
        colors = ButtonDefaults.outlinedButtonColors(
            containerColor = if (danger) c.dangerSoft else c.surfaceSubtle.copy(alpha = 0.5f),
            contentColor = if (danger) c.danger else c.ink,
        ),
        contentPadding = PaddingValues(horizontal = 14.dp, vertical = 0.dp),
    ) {
        Text(
            text = text,
            style = MaterialTheme.typography.labelLarge,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
fun PiksConfirmDialog(
    title: String,
    description: String,
    confirmLabel: String,
    danger: Boolean = false,
    onConfirm: () -> Unit,
    onDismiss: () -> Unit,
) {
    val c = PiksThemeColors.current
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = c.surfaceRaised,
        titleContentColor = c.ink,
        textContentColor = c.muted,
        shape = RoundedCornerShape(10.dp),
        title = { Text(title, style = MaterialTheme.typography.titleLarge) },
        text = { Text(description, style = MaterialTheme.typography.bodyMedium) },
        confirmButton = {
            Button(
                onClick = onConfirm,
                modifier = Modifier.height(PiksControlHeight),
                shape = RoundedCornerShape(6.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = if (danger) c.danger else c.accent,
                    contentColor = Color.White,
                ),
            ) {
                Text(confirmLabel)
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("Cancel", color = c.muted)
            }
        },
    )
}

@Composable
fun PiksPasswordConfirmDialog(
    title: String,
    description: String,
    confirmLabel: String,
    error: String?,
    submitting: Boolean,
    onConfirm: (password: String) -> Unit,
    onDismiss: () -> Unit,
) {
    val c = PiksThemeColors.current
    var password by remember { mutableStateOf("") }

    AlertDialog(
        onDismissRequest = { if (!submitting) onDismiss() },
        containerColor = c.surfaceRaised,
        titleContentColor = c.ink,
        textContentColor = c.muted,
        shape = RoundedCornerShape(10.dp),
        title = { Text(title, style = MaterialTheme.typography.titleLarge) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(description, style = MaterialTheme.typography.bodyMedium)
                PiksTextField(
                    value = password,
                    onValueChange = { password = it },
                    label = "Account password",
                    placeholder = "Enter password to authorize",
                    isPassword = true,
                    enabled = !submitting,
                )
                if (!error.isNullOrBlank()) {
                    Text(
                        text = error,
                        style = MaterialTheme.typography.bodySmall,
                        color = c.danger,
                        fontWeight = FontWeight.Medium,
                    )
                }
            }
        },
        confirmButton = {
            Button(
                onClick = { onConfirm(password) },
                enabled = password.isNotEmpty() && !submitting,
                modifier = Modifier.height(PiksControlHeight),
                shape = RoundedCornerShape(6.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = c.danger,
                    contentColor = Color.White,
                ),
            ) {
                if (submitting) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(14.dp),
                        strokeWidth = 2.dp,
                        color = Color.White,
                    )
                    Spacer(Modifier.width(8.dp))
                }
                Text(confirmLabel)
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss, enabled = !submitting) {
                Text("Cancel", color = c.muted)
            }
        },
    )
}

@Composable
fun SettingsStatusBadge(label: String, fg: Color, bg: Color) {
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(4.dp))
            .background(bg)
            .padding(horizontal = 6.dp, vertical = 2.dp),
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall,
            color = fg,
            fontWeight = FontWeight.Bold,
        )
    }
}

/**
 * Discrete slider with predefined cache size stops (Android only).
 * Snaps strictly to the supplied `(mb, label)` stops and clearly displays the active value.
 */
@Composable
fun PiksCacheSizeSlider(
    title: String,
    options: List<Pair<Int, String>>,
    selectedMb: Int,
    onSelectMb: (Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val c = PiksThemeColors.current
    val view = LocalView.current
    if (options.isEmpty()) return

    val selectedIndex = remember(options, selectedMb) {
        val exact = options.indexOfFirst { it.first == selectedMb }
        if (exact >= 0) exact else options.indices.minByOrNull { kotlin.math.abs(options[it].first - selectedMb) } ?: 0
    }
    val selectedOption = options[selectedIndex]
    val displayValue = remember(selectedOption) {
        when {
            selectedOption.first == 0 -> "Off"
            selectedOption.first >= 1024 && selectedOption.first % 1024 == 0 -> "${selectedOption.first / 1024} GB"
            else -> "${selectedOption.first} MB"
        }
    }

    Column(
        modifier = modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                text = title,
                style = MaterialTheme.typography.labelMedium,
                color = c.muted,
            )
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(6.dp))
                    .background(c.accentSoft)
                    .padding(horizontal = 8.dp, vertical = 3.dp),
            ) {
                Text(
                    text = displayValue,
                    style = MaterialTheme.typography.labelMedium,
                    color = c.accentInk,
                    fontWeight = FontWeight.Bold,
                )
            }
        }

        Slider(
            value = selectedIndex.toFloat(),
            onValueChange = { raw ->
                val nextIdx = raw.roundToInt().coerceIn(0, options.lastIndex)
                val nextMb = options[nextIdx].first
                if (nextMb != selectedMb) {
                    view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                    onSelectMb(nextMb)
                }
            },
            valueRange = 0f..options.lastIndex.toFloat(),
            steps = (options.size - 2).coerceAtLeast(0),
            colors = SliderDefaults.colors(
                thumbColor = c.accent,
                activeTrackColor = c.accent,
                inactiveTrackColor = c.borderStrong,
                activeTickColor = c.surface,
                inactiveTickColor = c.subtle,
            ),
            modifier = Modifier.fillMaxWidth(),
        )

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 4.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            options.forEachIndexed { idx, (mb, label) ->
                val active = idx == selectedIndex
                Text(
                    text = label,
                    style = MaterialTheme.typography.labelSmall,
                    color = if (active) c.accentInk else c.subtle,
                    fontWeight = if (active) FontWeight.Bold else FontWeight.Medium,
                    modifier = Modifier
                        .clip(RoundedCornerShape(4.dp))
                        .clickable {
                            if (mb != selectedMb) {
                                view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                                onSelectMb(mb)
                            }
                        }
                        .padding(horizontal = 3.dp, vertical = 2.dp),
                )
            }
        }
    }
}
