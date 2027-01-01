package com.piks.android.ui.components

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.ChevronRight
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.piks.android.R
import com.piks.android.data.PiksAppIcon
import com.piks.android.data.PiksAppIconChoice
import com.piks.android.data.PiksAppIconTheme
import com.piks.android.data.PiksAppIcons
import com.piks.android.ui.theme.PiksThemeColors

/** Settings row with the icon in use; a tap opens [PiksAppIconDialog]. */
@Composable
fun PiksAppIconRow(choice: PiksAppIconChoice, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val c = PiksThemeColors.current
    Row(
        modifier = modifier
            .fillMaxWidth()
            .clickable(onClickLabel = "Change app icon", role = Role.Button, onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        PiksAppIconPreview(choice.icon, choice.theme.isDark(), size = 40.dp)
        Column(modifier = Modifier.weight(1f)) {
            Text("App icon", style = MaterialTheme.typography.bodyMedium, color = c.ink)
            Text(
                text = "${choice.icon.name} · ${choice.theme.label}",
                style = MaterialTheme.typography.bodySmall,
                color = c.muted,
            )
        }
        Icon(
            imageVector = Icons.Outlined.ChevronRight,
            contentDescription = null,
            tint = c.subtle,
            modifier = Modifier.size(20.dp),
        )
    }
}

/** Picks the app icon's theme and color. Nothing changes until "Apply icon", so the launcher updates only once. */
@Composable
fun PiksAppIconDialog(
    current: PiksAppIconChoice,
    /** Empty hides the colors; the theme is always there. */
    colors: List<PiksAppIcon>,
    isLocked: (PiksAppIcon) -> Boolean,
    onLockedClick: () -> Unit,
    onApply: (PiksAppIconChoice) -> Unit,
    onDismiss: () -> Unit,
) {
    val c = PiksThemeColors.current
    var theme by rememberSaveable { mutableStateOf(current.theme) }
    var colorId by rememberSaveable { mutableStateOf(current.icon.id) }
    val color = PiksAppIcons.all.first { it.id == colorId }
    val draft = PiksAppIconChoice(color, theme)

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = c.surfaceRaised,
        titleContentColor = c.ink,
        textContentColor = c.muted,
        shape = RoundedCornerShape(10.dp),
        title = { Text("App icon", style = MaterialTheme.typography.titleLarge) },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(16.dp),
            ) {
                Column(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    PiksAppIconPreview(color, theme.isDark(), size = 68.dp)
                    Text(
                        text = "${color.name} · ${theme.label}",
                        style = MaterialTheme.typography.labelLarge,
                        color = c.ink,
                        textAlign = TextAlign.Center,
                    )
                }
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    SectionTitle("Icon theme")
                    PiksSegmentedBar(
                        options = PiksAppIconTheme.entries.map { it to it.label },
                        selected = theme,
                        onSelect = { theme = it },
                        modifier = Modifier.fillMaxWidth(),
                    )
                    Text(
                        text = "Auto follows your phone's dark mode, at the latest when you next open Piks. Light and Dark always stay the same.",
                        style = MaterialTheme.typography.bodySmall,
                        color = c.muted,
                    )
                }
                if (colors.isNotEmpty()) {
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        SectionTitle("Icon color")
                        ColorGrid(
                            colors = colors,
                            selected = color,
                            dark = theme.isDark(),
                            isLocked = isLocked,
                            onClick = { if (isLocked(it)) onLockedClick() else colorId = it.id },
                        )
                        if (colors.any(isLocked)) {
                            Text("Colors come with any paid plan.", style = MaterialTheme.typography.bodySmall, color = c.muted)
                        }
                    }
                }
            }
        },
        confirmButton = {
            PiksPrimaryButton(text = "Apply icon", onClick = { onApply(draft) }, enabled = draft != current)
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("Cancel", color = c.muted) }
        },
    )
}

@Composable
private fun SectionTitle(text: String) {
    Text(
        text = text,
        style = MaterialTheme.typography.labelMedium,
        color = PiksThemeColors.current.ink,
        modifier = Modifier.semantics { heading() },
    )
}

@Composable
private fun ColorGrid(
    colors: List<PiksAppIcon>,
    selected: PiksAppIcon,
    dark: Boolean,
    isLocked: (PiksAppIcon) -> Boolean,
    onClick: (PiksAppIcon) -> Unit,
) {
    // Large text needs the room for the names
    val perRow = if (LocalDensity.current.fontScale > 1.4f) 2 else 4
    Column(modifier = Modifier.selectableGroup(), verticalArrangement = Arrangement.spacedBy(4.dp)) {
        for (row in colors.chunked(perRow)) {
            Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                for (icon in row) {
                    ColorOption(
                        icon = icon,
                        dark = dark,
                        selected = icon == selected,
                        locked = isLocked(icon),
                        onClick = { onClick(icon) },
                        modifier = Modifier.weight(1f),
                    )
                }
                repeat(perRow - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

@Composable
private fun ColorOption(
    icon: PiksAppIcon,
    dark: Boolean,
    selected: Boolean,
    locked: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val c = PiksThemeColors.current
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(10.dp))
            .selectable(selected = selected, role = Role.RadioButton, onClick = onClick)
            .semantics {
                contentDescription = "${icon.name} app icon"
                if (locked) stateDescription = "Locked, comes with any paid plan"
            }
            .padding(vertical = 4.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Box {
            Box(
                modifier = Modifier
                    .border(2.dp, if (selected) c.accent else Color.Transparent, RoundedCornerShape(15.dp))
                    .padding(4.dp),
            ) {
                PiksAppIconPreview(icon, dark, size = 44.dp, modifier = Modifier.alpha(if (locked) 0.42f else 1f))
            }
            if (selected || locked) {
                Box(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .offset(x = 3.dp, y = (-3).dp)
                        .size(19.dp)
                        .clip(CircleShape)
                        .background(if (selected) c.accent else c.surfaceSubtle)
                        .border(1.5.dp, c.surfaceRaised, CircleShape),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        imageVector = if (selected) Icons.Outlined.Check else Icons.Filled.Lock,
                        contentDescription = null,
                        tint = if (selected) Color.White else c.ink,
                        modifier = Modifier.size(if (selected) 12.dp else 10.dp),
                    )
                }
            }
        }
        Text(
            text = icon.name,
            style = MaterialTheme.typography.labelSmall,
            color = if (selected) c.ink else c.muted,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            // The option already says its name
            modifier = Modifier.clearAndSetSemantics {},
        )
    }
}

/** The icon as the home screen shows it, apart from the launcher's own icon shape. */
@Composable
private fun PiksAppIconPreview(icon: PiksAppIcon, dark: Boolean, size: Dp, modifier: Modifier = Modifier) {
    Box(
        modifier = modifier
            .size(size)
            .clip(RoundedCornerShape(size * 0.25f))
            .background(Color(if (dark) icon.darkGround else icon.lightGround)),
    ) {
        // Where ic_launcher_foreground.xml puts the mark
        Image(
            painter = painterResource(if (dark) R.drawable.ic_piks_mark_dark else R.drawable.ic_piks_mark),
            contentDescription = null,
            modifier = Modifier
                .offset(x = size * 0.124f, y = size * 0.1125f)
                .size(size * 0.8f),
        )
    }
}

/** Auto shows what the phone uses right now, which can differ from the theme picked inside Piks. */
@Composable
private fun PiksAppIconTheme.isDark(): Boolean = when (this) {
    PiksAppIconTheme.AUTO -> isSystemInDarkTheme()
    PiksAppIconTheme.LIGHT -> false
    PiksAppIconTheme.DARK -> true
}
