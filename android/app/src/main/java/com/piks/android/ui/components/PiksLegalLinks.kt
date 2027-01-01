package com.piks.android.ui.components

import android.widget.Toast
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.text.LinkAnnotation
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withLink
import androidx.compose.ui.unit.dp
import com.piks.android.data.PiksLinks
import com.piks.android.ui.theme.PiksThemeColors

/** Small links to Piks's terms, privacy policy and support page. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun PiksLegalLinks(modifier: Modifier = Modifier) {
    FlowRow(
        modifier = modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(20.dp, Alignment.CenterHorizontally),
    ) {
        WebLink("Terms of Service", PiksLinks.TERMS)
        WebLink("Privacy Policy", PiksLinks.PRIVACY)
        WebLink("Support", PiksLinks.SUPPORT)
    }
}

@Composable
private fun WebLink(label: String, url: String) {
    val context = LocalContext.current
    val uriHandler = LocalUriHandler.current
    Box(modifier = Modifier.heightIn(min = 48.dp), contentAlignment = Alignment.Center) {
        Text(
            text = buildAnnotatedString {
                val link = LinkAnnotation.Url(url) {
                    try {
                        uriHandler.openUri(url)
                    } catch (_: IllegalArgumentException) {
                        Toast.makeText(context, "No browser found to open this page.", Toast.LENGTH_LONG).show()
                    }
                }
                withLink(link) { append(label) }
            },
            style = MaterialTheme.typography.labelSmall,
            color = PiksThemeColors.current.muted,
            maxLines = 1,
        )
    }
}
