package com.piks.android.ui.components

import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.piks.android.BuildConfig
import com.piks.android.ui.theme.PiksThemeColors

/** Closing mark at the very bottom of Settings: doomlabs, then Piks, then the app version. */
@Composable
fun PiksBrandFooter(modifier: Modifier = Modifier) {
    val c = PiksThemeColors.current
    Column(
        modifier = modifier.fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(11.dp),
    ) {
        Image(
            imageVector = PiksKuro.DoomlabsMark,
            contentDescription = "doomlabs",
            colorFilter = ColorFilter.tint(c.ink),
            modifier = Modifier.size(44.dp),
        )
        PiksLogo(
            modifier = Modifier
                .size(44.dp)
                .semantics {
                    contentDescription = "Piks"
                    role = Role.Image
                },
        )
        Text(
            text = "Piks v${BuildConfig.VERSION_NAME}",
            style = MaterialTheme.typography.labelSmall,
            color = c.muted,
        )
    }
}
