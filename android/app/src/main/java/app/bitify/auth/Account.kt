package app.bitify.auth

import android.app.Application
import android.os.SystemClock
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class Account(app: Application) : AndroidViewModel(app) {
    private val vault = Vault(app)
    private var session: Session? = null
    private var pending: Attempt? = null
    private var timeout: Job? = null
    private var interrupted = false
    var clientId by mutableStateOf(ANDROID_CLIENT_ID)
    var message by mutableStateOf("Checking local session…")
        private set
    var busy by mutableStateOf(false)
        private set
    var waiting by mutableStateOf(false)
        private set
    var expiry by mutableStateOf<Long?>(null)
        private set
    var storageError by mutableStateOf(false)
        private set

    init { load() }

    private fun work(block: suspend () -> Unit) {
        if (busy) return
        busy = true
        viewModelScope.launch {
            try {
                block()
            } catch (e: CancellationException) {
                throw e
            } catch (_: InvalidGrant) {
                message = "Authorization expired. Disconnect and sign in again."
            } catch (_: Exception) {
                message = if (storageError) "Secure storage unavailable. Unlock your device and retry."
                    else "Could not connect. Check your client ID and network."
            } finally {
                busy = false
            }
        }
    }

    private suspend fun <T> storage(action: () -> T): T {
        storageError = true
        return withContext(Dispatchers.IO) { action() }.also { storageError = false }
    }

    private fun display(value: Session?) {
        session = value
        expiry = value?.expiry
        message = when {
            value != null -> "Connected"
            interrupted -> "Login interrupted. Start a new sign-in."
            else -> "Signed out"
        }
        interrupted = false
    }

    fun load() = work {
        display(storage { vault.load() })
        if (due()) renew()
    }

    fun begin(): String {
        val attempt = Attempt(clientId, SystemClock.elapsedRealtime())
        pending = attempt
        waiting = true
        message = "Finish signing in through your browser."
        timeout = viewModelScope.launch {
            delay(TIMEOUT)
            this@Account.cancel("Login timed out. Try again.")
        }
        return attempt.url
    }

    fun cancel(reason: String = "Signed out") {
        timeout?.cancel()
        timeout = null
        pending = null
        waiting = false
        message = reason
    }

    fun callback(link: String) {
        val attempt = pending
        if (attempt == null) {
            if (session == null && link.startsWith("$REDIRECT?")) {
                interrupted = busy
                if (!busy) message = "Login interrupted. Start a new sign-in."
            }
            return
        }
        val request = try {
            attempt.redeem(link, SystemClock.elapsedRealtime())
        } catch (_: Denied) {
            return cancel("Authorization declined.")
        } catch (_: IllegalArgumentException) {
            message = "Invalid or expired callback. Cancel and try again."
            return
        }
        cancel("Connecting…")
        work { requestSession(attempt.id, request, null) }
    }

    private suspend fun requestSession(id: String, request: String, old: String?) {
        val value = withContext(Dispatchers.IO) { exchange(id, request, old) }
        storage { vault.save(value) }
        display(value)
    }

    private fun due() = expiry?.let { it <= System.currentTimeMillis() + 30_000 } == true

    private suspend fun renew() {
        val current = session ?: return
        message = "Refreshing session…"
        requestSession(current.id, current.refreshForm(), current.refresh)
    }

    fun refreshIfNeeded() {
        if (!storageError && due()) refresh()
    }

    fun refresh() = work { renew() }

    fun disconnect() = work {
        cancel("Removing local session…")
        storage { vault.clear() }
        display(null)
    }
}
