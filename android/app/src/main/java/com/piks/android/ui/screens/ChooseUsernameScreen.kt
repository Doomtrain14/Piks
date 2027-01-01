package com.piks.android.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.piks.android.data.api.UserProfile
import com.piks.android.data.api.UsernameAvailabilityResponse
import com.piks.android.ui.components.AnimatedPiksLogo
import com.piks.android.ui.components.PiksPrimaryButton
import com.piks.android.ui.components.PiksSurfaceCard
import com.piks.android.ui.components.PiksTextField
import com.piks.android.ui.components.piksTopBarPadding
import com.piks.android.ui.theme.PiksThemeColors
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

internal val PIKS_USERNAME_REGEX = Regex("^[a-zA-Z0-9][a-zA-Z0-9._-]{2,31}$")

internal fun cleanUsernameDraft(raw: String): String = raw.trim().trimStart('@').trim()

@Composable
fun ChooseUsernameScreen(
    suggestedUsername: String,
    onCheckAvailable: suspend (String) -> UsernameAvailabilityResponse,
    onConfirmUsername: suspend (String) -> Result<UserProfile>,
    onLogout: () -> Unit,
) {
    val c = PiksThemeColors.current
    val scope = rememberCoroutineScope()
    var draft by remember(suggestedUsername) { mutableStateOf(suggestedUsername) }
    var checking by remember { mutableStateOf(false) }
    var avail by remember { mutableStateOf<UsernameAvailabilityResponse?>(null) }
    var submitting by remember { mutableStateOf(false) }
    var errorMsg by remember { mutableStateOf<String?>(null) }

    val cleaned = remember(draft) { cleanUsernameDraft(draft) }
    val formatValid = remember(cleaned) { PIKS_USERNAME_REGEX.matches(cleaned) }

    LaunchedEffect(cleaned) {
        errorMsg = null
        if (cleaned.isEmpty() || !formatValid) {
            avail = null
            checking = false
            return@LaunchedEffect
        }
        checking = true
        delay(260L)
        avail = runCatching { onCheckAvailable(cleaned) }.getOrNull()
        checking = false
    }

    val availForCurrent = avail?.takeIf { it.username.equals(cleaned, ignoreCase = true) }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(c.canvas)
            .background(
                Brush.radialGradient(
                    colors = listOf(
                        c.accent.copy(alpha = if (c.isDark) 0.18f else 0.11f),
                        Color.Transparent,
                    ),
                    radius = 900f,
                ),
            )
            .piksTopBarPadding()
            .navigationBarsPadding()
            .imePadding(),
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 32.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
        ) {
            Column(
                modifier = Modifier.widthIn(max = 420.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                AnimatedPiksLogo(modifier = Modifier.size(60.dp), continuousPulse = submitting)
                Spacer(Modifier.height(16.dp))
                Text(
                    text = "Choose your username",
                    style = MaterialTheme.typography.headlineSmall,
                    color = c.ink,
                    fontWeight = FontWeight.Bold,
                    textAlign = TextAlign.Center,
                )
                Spacer(Modifier.height(6.dp))
                Text(
                    text = "People use your @username to invite you to shared albums. You can change it once later in Settings.",
                    style = MaterialTheme.typography.bodySmall,
                    color = c.muted,
                    textAlign = TextAlign.Center,
                )
                Spacer(Modifier.height(22.dp))

                PiksSurfaceCard(modifier = Modifier.fillMaxWidth(), padding = 20.dp) {
                    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        PiksTextField(
                            value = draft,
                            onValueChange = { draft = it },
                            label = "Username",
                            placeholder = "e.g. maria.s",
                            enabled = !submitting,
                            keyboardOptions = KeyboardOptions(
                                keyboardType = KeyboardType.Ascii,
                                autoCorrectEnabled = false,
                                capitalization = KeyboardCapitalization.None,
                            ),
                        )

                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            when {
                                cleaned.isEmpty() -> Text(
                                    text = "3–32 characters: letters, numbers, dots, hyphens or underscores.",
                                    style = MaterialTheme.typography.labelSmall,
                                    color = c.subtle,
                                )
                                !formatValid -> {
                                    Icon(Icons.Outlined.Close, contentDescription = null, tint = c.danger, modifier = Modifier.size(15.dp))
                                    Text(
                                        text = "3–32 characters starting with a letter or number.",
                                        style = MaterialTheme.typography.labelSmall,
                                        color = c.danger,
                                    )
                                }
                                checking -> {
                                    CircularProgressIndicator(modifier = Modifier.size(13.dp), strokeWidth = 2.dp, color = c.accent)
                                    Text(
                                        text = "Checking @$cleaned…",
                                        style = MaterialTheme.typography.labelSmall,
                                        color = c.muted,
                                    )
                                }
                                availForCurrent?.available == true -> {
                                    Icon(Icons.Outlined.Check, contentDescription = null, tint = c.success, modifier = Modifier.size(15.dp))
                                    Text(
                                        text = "@$cleaned is available",
                                        style = MaterialTheme.typography.labelSmall,
                                        color = c.success,
                                        fontWeight = FontWeight.SemiBold,
                                    )
                                }
                                availForCurrent != null && !availForCurrent.available -> {
                                    Icon(Icons.Outlined.Close, contentDescription = null, tint = c.danger, modifier = Modifier.size(15.dp))
                                    Text(
                                        text = availForCurrent.message ?: "That username is already taken.",
                                        style = MaterialTheme.typography.labelSmall,
                                        color = c.danger,
                                    )
                                }
                            }
                        }

                        if (!errorMsg.isNullOrBlank()) {
                            Box(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(c.dangerSoft)
                                    .border(1.dp, c.danger.copy(alpha = 0.3f), RoundedCornerShape(8.dp))
                                    .padding(horizontal = 12.dp, vertical = 9.dp),
                            ) {
                                Text(errorMsg!!, style = MaterialTheme.typography.bodySmall, color = c.danger)
                            }
                        }

                        PiksPrimaryButton(
                            text = if (submitting) "Saving…" else "Continue as @${cleaned.ifEmpty { suggestedUsername }}",
                            enabled = !submitting && formatValid && (availForCurrent == null || availForCurrent.available),
                            modifier = Modifier.fillMaxWidth(),
                            onClick = {
                                scope.launch {
                                    submitting = true
                                    errorMsg = null
                                    val res = onConfirmUsername(cleaned)
                                    res.onFailure { err ->
                                        errorMsg = err.message ?: "Could not save username"
                                    }
                                    submitting = false
                                }
                            },
                        )

                        TextButton(
                            onClick = onLogout,
                            enabled = !submitting,
                            modifier = Modifier.align(Alignment.CenterHorizontally),
                        ) {
                            Text("Sign out", color = c.muted)
                        }
                    }
                }
            }
        }
    }
}
