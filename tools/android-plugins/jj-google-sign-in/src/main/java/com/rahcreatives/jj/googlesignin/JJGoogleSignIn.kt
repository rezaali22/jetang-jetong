package com.rahcreatives.jj.googlesignin

import android.util.Log
import androidx.credentials.ClearCredentialStateRequest
import androidx.credentials.CredentialManager
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import androidx.credentials.exceptions.NoCredentialException
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import com.google.android.libraries.identity.googleid.GoogleIdTokenParsingException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

/**
 * "Sign in with Google" for Jetang Jetong through Android's Credential Manager.
 *
 * GDScript side (res://src/auth/google_sign_in.gd):
 *   var p = Engine.get_singleton("JJGoogleSignIn")
 *   p.sign_in_succeeded.connect(...)   # (id_token, email, display_name)
 *   p.sign_in_failed.connect(...)      # (code, detail)
 *   p.signIn(web_client_id, sha256_hex_of_raw_nonce)
 *
 * Failure codes: "cancelled" (player closed the sheet), "no_account" (no
 * Google account usable), "offline", "failed" (anything else; the detail and
 * logcat tag JJGoogleSignIn say why, e.g. a SHA-1 missing in Google Cloud).
 */
class JJGoogleSignIn(godot: Godot) : GodotPlugin(godot) {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    override fun getPluginName(): String = "JJGoogleSignIn"

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo("sign_in_succeeded", String::class.java, String::class.java, String::class.java),
        SignalInfo("sign_in_failed", String::class.java, String::class.java),
    )

    /** Opens Google's sign-in sheet. [hashedNonce] goes into the ID token. */
    @UsedByGodot
    fun signIn(webClientId: String, hashedNonce: String) {
        val act = activity
        if (act == null) {
            fail("failed", "no activity")
            return
        }
        val option = GetSignInWithGoogleOption.Builder(webClientId)
            .setNonce(hashedNonce)
            .build()
        val request = GetCredentialRequest.Builder()
            .addCredentialOption(option)
            .build()
        scope.launch {
            try {
                val result = CredentialManager.create(act).getCredential(act, request)
                val credential = result.credential
                if (credential is CustomCredential &&
                    credential.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL
                ) {
                    val google = GoogleIdTokenCredential.createFrom(credential.data)
                    emit("sign_in_succeeded", google.idToken, google.id, google.displayName ?: "")
                } else {
                    fail("failed", "unexpected credential type ${credential.type}")
                }
            } catch (e: GetCredentialCancellationException) {
                fail("cancelled", e.message ?: "")
            } catch (e: NoCredentialException) {
                fail("no_account", e.message ?: "")
            } catch (e: GetCredentialException) {
                val detail = "${e.type}: ${e.message}"
                fail(if (detail.contains("network", ignoreCase = true)) "offline" else "failed", detail)
            } catch (e: GoogleIdTokenParsingException) {
                fail("failed", "bad id token: ${e.message}")
            }
        }
    }

    /** Forgets the chosen account, so the next sign-in shows the picker again. */
    @UsedByGodot
    fun signOut() {
        val act = activity ?: return
        scope.launch {
            try {
                CredentialManager.create(act).clearCredentialState(ClearCredentialStateRequest())
            } catch (e: Exception) {
                Log.w(TAG, "clearCredentialState failed", e)
            }
        }
    }

    override fun onMainDestroy() {
        scope.cancel()
        super.onMainDestroy()
    }

    private fun fail(code: String, detail: String) {
        Log.w(TAG, "sign-in failed [$code] $detail")
        emit("sign_in_failed", code, detail)
    }

    private fun emit(signal: String, vararg args: Any) {
        // Hand the result to Godot on its own thread.
        runOnRenderThread { emitSignal(signal, *args) }
    }

    private companion object {
        const val TAG = "JJGoogleSignIn"
    }
}
