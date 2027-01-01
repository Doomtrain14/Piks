package com.piks.android.ui.components

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import androidx.credentials.CredentialManager
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.NoCredentialException
import com.google.android.libraries.identity.googleid.GetGoogleIdOption
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import com.piks.android.viewmodel.GoogleSignInResult

private tailrec fun Context.findActivity(): Activity? = when (this) {
    is Activity -> this
    is ContextWrapper -> baseContext.findActivity()
    else -> null
}

/**
 * Shows Google's account sheet. Pass a fresh [nonce] when the sign-in has to be a new one: without it Google may hand
 * back a token from earlier.
 */
suspend fun requestGoogleIdToken(context: Context, clientId: String, nonce: String? = null): GoogleSignInResult {
    val activityContext: Context = context.findActivity() ?: context
    val credentialManager = CredentialManager.create(activityContext)
    val result = runCatching {
        val signInOption = GetSignInWithGoogleOption.Builder(clientId)
            .apply { nonce?.let { setNonce(it) } }
            .build()
        val req = GetCredentialRequest.Builder()
            .addCredentialOption(signInOption)
            .build()
        credentialManager.getCredential(activityContext, req)
    }.recoverCatching { firstErr ->
        if (firstErr is GetCredentialCancellationException) throw firstErr
        val fallbackOption = GetGoogleIdOption.Builder()
            .setFilterByAuthorizedAccounts(false)
            .setServerClientId(clientId)
            .setAutoSelectEnabled(false)
            .apply { nonce?.let { setNonce(it) } }
            .build()
        val fallbackReq = GetCredentialRequest.Builder()
            .addCredentialOption(fallbackOption)
            .build()
        credentialManager.getCredential(activityContext, fallbackReq)
    }
    return result.fold(
        onSuccess = { resp ->
            val cred = resp.credential
            if (cred is CustomCredential && cred.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL) {
                val g = GoogleIdTokenCredential.createFrom(cred.data)
                GoogleSignInResult.Success(g.idToken, g.displayName)
            } else {
                GoogleSignInResult.Failed("Unexpected credential returned by Google Sign-In.")
            }
        },
        onFailure = { err ->
            val detail = err.message.orEmpty()
            when {
                detail.contains("16") || detail.contains("28444") ||
                    detail.contains("reauth", ignoreCase = true) ||
                    detail.contains("UNREGISTERED", ignoreCase = true) ->
                    GoogleSignInResult.Failed(
                        "Google rejected this app (Android OAuth client / SHA-1 not registered for com.piks.android).",
                    )
                err is NoCredentialException ->
                    GoogleSignInResult.Failed(
                        "Google Sign-In unavailable on this device (ensure a Google account is signed in and SHA-1 matches).",
                    )
                err is GetCredentialCancellationException -> GoogleSignInResult.Cancelled
                else -> GoogleSignInResult.Failed(err.localizedMessage ?: "Google Sign-In failed.")
            }
        },
    )
}
