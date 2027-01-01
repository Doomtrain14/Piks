package com.piks.android.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.piks.android.data.PiksAppIcon
import com.piks.android.ui.theme.PiksThemeColors

/** Settings row to pick the app icon's color. The swatches show the real icon colors, which don't change in dark mode. */
@Composable
fun PiksAppIconPicker(
    icons: List<PiksAppIcon>,
    current: PiksAppIcon,
    isLocked: (PiksAppIcon) -> Boolean,
    onSelect: (PiksAppIcon) -> Unit,
    onLockedClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val c = PiksThemeColors.current
    Column(modifier = modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("App icon", style = MaterialTheme.typography.bodyMedium, color = c.ink)
            Text(
                text = current.name,
                style = MaterialTheme.typography.bodyMedium,
                color = c.muted,
                textAlign = TextAlign.End,
                modifier = Modifier.weight(1f),
            )
        }
        BoxWithConstraints(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(12.dp))
                .background(c.surfaceSubtle)
                .padding(horizontal = 6.dp, vertical = 2.dp),
        ) {
            val perRow = if (maxWidth / 8 >= 34.dp) 8 else 4
            Column(modifier = Modifier.selectableGroup()) {
                for (row in icons.chunked(perRow)) {
                    Row {
                        for (icon in row) {
                            val locked = isLocked(icon)
                            Swatch(
                                icon = icon,
                                selected = icon == current,
                                locked = locked,
                                onClick = { if (locked) onLockedClick() else onSelect(icon) },
                                modifier = Modifier.weight(1f),
                            )
                        }
                        // A short list keeps the same spacing as the full one
                        if (row.size < perRow) Spacer(Modifier.weight((perRow - row.size).toFloat()))
                    }
                }
            }
        }
        if (icons.any(isLocked)) {
            Text("Colors come with any paid plan.", style = MaterialTheme.typography.bodySmall, color = c.muted)
        }
    }
}

@Composable
private fun Swatch(
    icon: PiksAppIcon,
    selected: Boolean,
    locked: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val c = PiksThemeColors.current
    val ground = Color(icon.ground)
    Box(
        modifier = modifier
            .height(44.dp)
            .clip(RoundedCornerShape(10.dp))
            .selectable(selected = selected, role = Role.RadioButton, onClick = onClick)
            .semantics {
                contentDescription = "${icon.name} app icon"
                if (locked) stateDescription = "Locked, comes with any paid plan"
            },
        contentAlignment = Alignment.Center,
    ) {
        if (selected) Box(Modifier.size(34.dp).border(2.dp, c.accent, CircleShape))
        Box(
            modifier = Modifier
                .size(26.dp)
                .clip(CircleShape)
                .background(if (locked) ground.copy(alpha = 0.42f).compositeOver(c.surfaceSubtle) else ground)
                .border(1.dp, c.border, CircleShape),
            contentAlignment = Alignment.Center,
        ) {
            when {
                selected -> Icon(Icons.Outlined.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(16.dp))
                locked -> Icon(Icons.Filled.Lock, contentDescription = null, tint = c.ink, modifier = Modifier.size(12.dp))
            }
        }
    }
}
