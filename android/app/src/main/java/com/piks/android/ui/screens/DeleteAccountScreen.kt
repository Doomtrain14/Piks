package com.piks.android.ui.screens

import android.os.Build
import android.view.Window
import android.view.WindowManager
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.CreditCard
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.DialogWindowProvider
import androidx.core.view.WindowCompat
import com.piks.android.data.PiksAccountDeletion
import com.piks.android.data.PiksAccountDeletion.Blocked
import com.piks.android.data.PiksAccountDeletion.IdentityCheck
import com.piks.android.data.api.AccountDeletionInfo
import com.piks.android.data.api.AccountSubscription
import com.piks.android.ui.components.PiksSegmentedBar
import com.piks.android.ui.components.PiksSurfaceCard
import com.piks.android.ui.components.PiksTextField
import com.piks.android.ui.components.PiksTypedConfirmation
import com.piks.android.ui.components.toastsStayClear
import com.piks.android.ui.components.PiksToastPage
import com.piks.android.ui.components.LocalPiksToasts
import com.piks.android.ui.components.toastsAvoid
import com.piks.android.ui.theme.PiksThemeColors
import com.piks.android.viewmodel.AccountDeletionState

/** Settings > Delete Account: what goes, who's asking, the typed word, and one red button. */
@Composable
fun DeleteAccountScreen(
    state: AccountDeletionState,
    username: String,
    onClose: () -> Unit,
    onRetry: () -> Unit,
    onChooseCheck: (IdentityCheck) -> Unit,
    onGoogleSignIn: () -> Unit,
    onSubmit: (password: String, typedWord: String) -> Unit,
    onCheckAgain: () -> Unit,
) {
    val c = PiksThemeColors.current
    Dialog(
        onDismissRequest = onClose,
        properties = DialogProperties(
            dismissOnClickOutside = false,
            usePlatformDefaultWidth = false,
            decorFitsSystemWindows = false,
        ),
    ) {
        val window = (LocalView.current.parent as? DialogWindowProvider)?.window
        SideEffect { window?.let { fillScreen(it, darkTheme = c.isDark) } }
        val scrollState = rememberScrollState()
        LaunchedEffect(state.message, state.busy) {
            if (state.message != null || state.busy) {
                // Once the new text has its place, show it together with the button
                withFrameNanos { }
                scrollState.animateScrollTo(scrollState.maxValue)
            }
        }
        Surface(modifier = Modifier.fillMaxSize(), color = c.canvas, contentColor = c.ink) {
            PiksToastPage(atTop = true) {
                Column(modifier = Modifier.fillMaxSize().safeDrawingPadding()) {
                    Row(
                        modifier = Modifier.fillMaxWidth().toastsStayClear().padding(horizontal = 4.dp, vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        IconButton(onClick = onClose, enabled = !state.busy) {
                            Icon(
                                Icons.AutoMirrored.Outlined.ArrowBack,
                                contentDescription = "Back to Settings",
                                tint = if (state.busy) c.subtle else c.ink,
                            )
                        }
                        Text(
                            text = "Delete Account",
                            style = MaterialTheme.typography.titleLarge,
                            color = c.ink,
                            modifier = Modifier.semantics { heading() },
                        )
                    }
                    Box(
                        modifier = Modifier.fillMaxSize().verticalScroll(scrollState),
                        contentAlignment = Alignment.TopCenter,
                    ) {
                        Column(
                            modifier = Modifier
                                .widthIn(max = 560.dp)
                                .fillMaxWidth()
                                .padding(horizontal = 16.dp)
                                .padding(top = 4.dp, bottom = 24.dp),
                            verticalArrangement = Arrangement.spacedBy(16.dp),
                        ) {
                            val info = state.info
                            when {
                                state.loading -> Loading()
                                state.loadError != null -> LoadError(state.loadError, onRetry)
                                state.blocked != null -> BlockedMessage(state.blocked, info)
                                info != null -> DeletionForm(
                                    state = state,
                                    info = info,
                                    username = username,
                                    onChooseCheck = onChooseCheck,
                                    onGoogleSignIn = onGoogleSignIn,
                                    onSubmit = onSubmit,
                                    onCheckAgain = onCheckAgain,
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

/** Dialog windows normally stay between the system bars. This one is a page, so it goes behind them. */
@Suppress("DEPRECATION") // The bar colors are still needed before Android 15
private fun fillScreen(window: Window, darkTheme: Boolean) {
    window.setDimAmount(0f)
    window.setLayout(WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT)
    window.addFlags(
        WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
            WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS,
    )
    window.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE)
    window.statusBarColor = android.graphics.Color.TRANSPARENT
    window.navigationBarColor = android.graphics.Color.TRANSPARENT
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        window.attributes = window.attributes.apply { fitInsetsTypes = 0 }
    }
    WindowCompat.getInsetsController(window, window.decorView).apply {
        isAppearanceLightStatusBars = !darkTheme
        isAppearanceLightNavigationBars = !darkTheme
    }
}

@Composable
private fun Loading() {
    Box(Modifier.fillMaxWidth().padding(top = 72.dp), contentAlignment = Alignment.Center) {
        CircularProgressIndicator(color = PiksThemeColors.current.accent, modifier = Modifier.size(28.dp))
    }
}

@Composable
private fun LoadError(message: String, onRetry: () -> Unit) {
    Notice(title = "Couldn't load this page", text = message) {
        WideButton("Try again", onClick = onRetry)
    }
}

@Composable
private fun BlockedMessage(reason: Blocked, info: AccountDeletionInfo?) {
    when (reason) {
        Blocked.ADMIN_ACCOUNT -> Notice(
            title = "Administrator accounts cannot be deleted",
            text = "Deleting an administrator account from Delete Account is not permitted.",
        )
        Blocked.LAST_ADMIN -> Notice(
            title = "You're the only administrator",
            text = "This server needs at least one administrator, so your account can't be deleted yet. " +
                "Open Admin, make someone else an administrator, then come back here.",
        )
        Blocked.NO_IDENTITY_CHECK -> {
            val openLink = rememberLinkOpener()
            val usesApple = info?.reauthMethods?.contains("apple") == true
            Notice(
                title = "We can't confirm it's you here",
                text = if (usesApple) {
                    "You sign in to Piks with Apple, and that isn't available on Android. " +
                        "Delete your account in Piks on an iPhone or iPad, or see our support page for other ways."
                } else {
                    "This account has no password, and this server can't check another sign-in. " +
                        "Ask the server's administrator to delete it, or see our support page for help."
                },
            ) {
                WideButton("Open support page") { openLink(PiksAccountDeletion.SUPPORT_URL) }
            }
        }
    }
}

@Composable
private fun Notice(title: String, text: String, action: (@Composable () -> Unit)? = null) {
    val c = PiksThemeColors.current
    PiksSurfaceCard(modifier = Modifier.fillMaxWidth()) {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Column(
                modifier = Modifier.semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite },
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Text(title, style = MaterialTheme.typography.titleMedium, color = c.ink)
                Text(text, style = MaterialTheme.typography.bodyMedium, color = c.muted)
            }
            action?.invoke()
        }
    }
}

@Composable
private fun DeletionForm(
    state: AccountDeletionState,
    info: AccountDeletionInfo,
    username: String,
    onChooseCheck: (IdentityCheck) -> Unit,
    onGoogleSignIn: () -> Unit,
    onSubmit: (password: String, typedWord: String) -> Unit,
    onCheckAgain: () -> Unit,
) {
    val c = PiksThemeColors.current
    val focusManager = LocalFocusManager.current
    var password by remember { mutableStateOf("") }
    var typedWord by remember { mutableStateOf("") }
    val editable = !state.busy && !state.outcomeUnknown

    Text(
        text = "This deletes the account @$username and everything in it for good. It can't be undone.",
        style = MaterialTheme.typography.bodyLarge,
        color = c.ink,
    )

    PiksSurfaceCard(modifier = Modifier.fillMaxWidth()) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            SectionTitle("What gets deleted")
            PiksAccountDeletion.whatIsDeleted(info).forEach { line ->
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    val style = MaterialTheme.typography.bodyMedium
                    // As tall as one line of text, so the dot sits beside the first line at any text size
                    Box(
                        modifier = Modifier.height(with(LocalDensity.current) { style.lineHeight.toDp() }),
                        contentAlignment = Alignment.Center,
                    ) {
                        Box(Modifier.size(5.dp).clip(CircleShape).background(c.danger))
                    }
                    Text(line, style = style, color = c.ink)
                }
            }
            Text(
                text = "Want to keep your photos? Download them before you go on. " +
                    "Photos in your phone's gallery stay where they are.",
                style = MaterialTheme.typography.bodyMedium,
                color = c.muted,
                modifier = Modifier.padding(top = 4.dp),
            )
        }
    }

    info.activeSubscription?.let { SubscriptionWarning(it) }

    PiksSurfaceCard(modifier = Modifier.fillMaxWidth()) {
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            SectionTitle("Confirm it's you")
            if (state.checks.size > 1) {
                PiksSegmentedBar(
                    options = state.checks.map { it to if (it == IdentityCheck.GOOGLE) "Google" else "Password" },
                    selected = state.check ?: state.checks.first(),
                    onSelect = { if (editable) onChooseCheck(it) },
                    equalWidth = true,
                    modifier = Modifier.fillMaxWidth(),
                )
            }
            when (state.check) {
                IdentityCheck.PASSWORD -> PiksTextField(
                    value = password,
                    onValueChange = { password = it },
                    label = "Account password",
                    isPassword = true,
                    enabled = editable,
                    keyboardOptions = KeyboardOptions(
                        keyboardType = KeyboardType.Password,
                        imeAction = ImeAction.Done,
                    ),
                )
                IdentityCheck.GOOGLE -> GoogleCheck(
                    confirmed = state.googleConfirmed,
                    busy = state.googleBusy,
                    enabled = editable,
                    onSignIn = onGoogleSignIn,
                )
                null -> Unit
            }
        }
    }

    state.message?.let { message ->
        Text(
            text = message,
            style = MaterialTheme.typography.bodyMedium,
            color = if (state.outcomeUnknown) c.ink else c.danger,
            fontWeight = FontWeight.Medium,
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(8.dp))
                .background(if (state.outcomeUnknown) c.warningSoft else c.dangerSoft)
                .padding(12.dp)
                .semantics { liveRegion = LiveRegionMode.Polite },
        )
    }

    if (state.outcomeUnknown) {
        WideButton(
            text = if (state.checkingOutcome) "Checking…" else "Check again",
            loading = state.checkingOutcome,
            onClick = onCheckAgain,
        )
    } else {
        WideButton(
            text = when {
                state.deleting -> "Deleting your account…"
                state.checkingOutcome -> "Checking your account…"
                else -> "Delete my account"
            },
            danger = true,
            loading = state.busy,
            enabled = state.canSubmit(password, typedWord),
            onClick = {
                focusManager.clearFocus()
                onSubmit(password, typedWord)
            },
        )
        if (state.busy) {
            Text(
                text = "Keep Piks open until this is done.",
                style = MaterialTheme.typography.bodySmall,
                color = c.muted,
                textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth(),
            )
        }
    }
}

@Composable
private fun SectionTitle(text: String) {
    Text(
        text = text,
        style = MaterialTheme.typography.titleMedium,
        color = PiksThemeColors.current.ink,
        modifier = Modifier.semantics { heading() },
    )
}

@Composable
private fun SubscriptionWarning(subscription: AccountSubscription) {
    val c = PiksThemeColors.current
    val openLink = rememberLinkOpener()
    Surface(
        modifier = Modifier.fillMaxWidth(),
        color = c.warningSoft,
        shape = RoundedCornerShape(8.dp),
        border = BorderStroke(1.dp, c.warning.copy(alpha = 0.45f)),
    ) {
        Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Icon(
                    Icons.Outlined.CreditCard,
                    contentDescription = null,
                    tint = c.warning,
                    modifier = Modifier.size(20.dp),
                )
                SectionTitle("Cancel your subscription too")
            }
            Text(
                text = PiksAccountDeletion.subscriptionWarning(subscription),
                style = MaterialTheme.typography.bodyMedium,
                color = c.ink,
            )
            subscription.manageUrl?.let { url ->
                WideButton("Manage subscriptions") { openLink(url) }
            }
        }
    }
}

@Composable
private fun GoogleCheck(confirmed: Boolean, busy: Boolean, enabled: Boolean, onSignIn: () -> Unit) {
    val c = PiksThemeColors.current
    if (confirmed) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = 44.dp)
                .semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite },
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Icon(Icons.Outlined.CheckCircle, contentDescription = null, tint = c.success, modifier = Modifier.size(20.dp))
            Text("Signed in with Google", style = MaterialTheme.typography.bodyMedium, color = c.ink)
        }
        return
    }
    OutlinedButton(
        onClick = onSignIn,
        enabled = enabled && !busy,
        modifier = Modifier.fillMaxWidth().heightIn(min = 44.dp),
        shape = RoundedCornerShape(8.dp),
        border = BorderStroke(1.dp, c.borderStrong),
        colors = ButtonDefaults.outlinedButtonColors(containerColor = if (c.isDark) Color.White else c.surface),
    ) {
        if (busy) {
            CircularProgressIndicator(Modifier.size(18.dp), color = Color(0xFF4285F4), strokeWidth = 2.dp)
        } else {
            Box(
                modifier = Modifier
                    .size(20.dp)
                    .clip(CircleShape)
                    .background(Color(0xFF4285F4))
                    .clearAndSetSemantics {},
                contentAlignment = Alignment.Center,
            ) {
                Text("G", style = MaterialTheme.typography.labelSmall, color = Color.White, fontWeight = FontWeight.ExtraBold)
            }
        }
        Spacer(Modifier.width(10.dp))
        Text("Sign in again with Google", color = if (c.isDark) Color(0xFF0F172A) else c.ink)
    }
}

/** Grows with large text, unlike the fixed height of the buttons in lists and dialogs. */
@Composable
private fun WideButton(
    text: String,
    danger: Boolean = false,
    loading: Boolean = false,
    enabled: Boolean = true,
    onClick: () -> Unit,
) {
    val c = PiksThemeColors.current
    val shape = RoundedCornerShape(8.dp)
    val modifier = Modifier.fillMaxWidth().toastsAvoid().heightIn(min = 48.dp)
    val label: @Composable () -> Unit = {
        if (loading) {
            CircularProgressIndicator(
                modifier = Modifier.size(16.dp),
                strokeWidth = 2.dp,
                color = if (danger) c.danger else c.accent,
            )
            Spacer(Modifier.width(8.dp))
        }
        Text(text, style = MaterialTheme.typography.labelLarge, textAlign = TextAlign.Center)
    }
    if (danger) {
        Button(
            onClick = onClick,
            enabled = enabled && !loading,
            modifier = modifier,
            shape = shape,
            colors = ButtonDefaults.buttonColors(containerColor = c.danger, contentColor = Color.White),
        ) { label() }
    } else {
        OutlinedButton(
            onClick = onClick,
            enabled = enabled && !loading,
            modifier = modifier,
            shape = shape,
            border = BorderStroke(1.dp, c.borderStrong),
            colors = ButtonDefaults.outlinedButtonColors(containerColor = c.surface, contentColor = c.ink),
        ) { label() }
    }
}

@Composable
private fun rememberLinkOpener(): (String) -> Unit {
    val toasts = LocalPiksToasts.current
    val uriHandler = LocalUriHandler.current
    return { url ->
        try {
            uriHandler.openUri(url)
        } catch (_: IllegalArgumentException) {
            toasts.show("No browser found to open this page.")
        }
    }
}
