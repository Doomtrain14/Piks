package com.piks.android.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.DialogProperties
import com.piks.android.data.PiksPermanentDeletion
import com.piks.android.ui.theme.PiksThemeColors
import kotlinx.coroutines.delay

/**
 * Comes before everything that removes items from Trash for good: the red button only works once "delete" is typed or
 * pasted into the field.
 */
@Composable
fun PiksDeleteForeverDialog(
    title: String,
    message: String,
    confirmLabel: String,
    onConfirm: () -> Unit,
    onDismiss: () -> Unit,
) {
    val c = PiksThemeColors.current
    var input by remember { mutableStateOf("") }

    AlertDialog(
        onDismissRequest = onDismiss,
        // Keeps both buttons above the keyboard; the text scrolls when there is little room
        modifier = Modifier.safeDrawingPadding(),
        properties = DialogProperties(decorFitsSystemWindows = false),
        containerColor = c.surfaceRaised,
        titleContentColor = c.ink,
        textContentColor = c.muted,
        shape = RoundedCornerShape(10.dp),
        title = { Text(title, style = MaterialTheme.typography.titleLarge) },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text(message, style = MaterialTheme.typography.bodyMedium)
                PiksTypedConfirmation(word = PiksPermanentDeletion.WORD, input = input, onInputChange = { input = it })
            }
        },
        confirmButton = {
            PiksPrimaryButton(
                text = confirmLabel,
                onClick = onConfirm,
                enabled = PiksPermanentDeletion.isConfirmed(input),
                danger = true,
            )
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("Cancel", color = c.muted) }
        },
    )
}

/** A word with a copy button, and the field to type or paste it into. */
@Composable
fun PiksTypedConfirmation(
    word: String,
    input: String,
    onInputChange: (String) -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
) {
    val c = PiksThemeColors.current
    val clipboard = LocalClipboardManager.current
    var copied by remember { mutableStateOf(false) }
    LaunchedEffect(copied) {
        if (copied) {
            delay(2_000)
            copied = false
        }
    }
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text("To confirm, type or paste this word:", style = MaterialTheme.typography.bodyMedium, color = c.muted)
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(8.dp))
                .background(c.surfaceSubtle)
                .border(1.dp, c.border, RoundedCornerShape(8.dp))
                .padding(start = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                text = word,
                style = MaterialTheme.typography.bodyMedium,
                fontFamily = FontFamily.Monospace,
                fontWeight = FontWeight.Bold,
                color = c.ink,
                modifier = Modifier.weight(1f),
            )
            TextButton(
                onClick = {
                    clipboard.setText(AnnotatedString(word))
                    copied = true
                },
                modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
            ) {
                Icon(
                    imageVector = if (copied) Icons.Outlined.Check else Icons.Outlined.ContentCopy,
                    contentDescription = null,
                    tint = if (copied) c.success else c.accent,
                    modifier = Modifier.size(16.dp),
                )
                Text(
                    text = if (copied) "Copied" else "Copy",
                    color = if (copied) c.success else c.accent,
                    maxLines = 1,
                    modifier = Modifier.padding(start = 6.dp),
                )
            }
        }
        PiksTextField(
            value = input,
            onValueChange = onInputChange,
            placeholder = "Type $word",
            enabled = enabled,
            keyboardOptions = KeyboardOptions(
                capitalization = if (word == word.uppercase()) {
                    KeyboardCapitalization.Characters
                } else {
                    KeyboardCapitalization.None
                },
                autoCorrectEnabled = false,
                imeAction = ImeAction.Done,
            ),
        )
    }
}
