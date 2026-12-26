package app.bitify.auth

import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.browser.customtabs.CustomTabsIntent
import androidx.core.net.toUri
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import java.text.DateFormat
import java.util.Date

class MainActivity : ComponentActivity() {
    private val account by viewModels<Account>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handle(intent)
        setContent {
            MaterialTheme(colorScheme = lightColorScheme(
                primary = Color(0xFF2545A4), background = Color(0xFFFAFAFC),
                onBackground = Color(0xFF161B26), error = Color(0xFFA21B30)
            )) {
                Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                    AccountScreen(account) {
                        val uri = account.begin().toUri()
                        try {
                            CustomTabsIntent.Builder().build().launchUrl(this, uri)
                        } catch (_: ActivityNotFoundException) {
                            account.cancel("Install a browser to connect.")
                        }
                    }
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handle(intent)
    }

    private fun handle(intent: Intent) {
        if (intent.action != Intent.ACTION_VIEW) return
        val link = intent.dataString
        intent.data = null
        if (link != null) account.callback(link)
    }

    override fun onResume() {
        super.onResume()
        account.refreshIfNeeded()
    }
}

@Composable
private fun AccountScreen(account: Account, connect: () -> Unit) {
    var confirm by remember { mutableStateOf(false) }
    Box(Modifier.safeDrawingPadding(), contentAlignment = Alignment.Center) {
        Column(
            Modifier.widthIn(max = 560.dp).fillMaxWidth().verticalScroll(rememberScrollState()).padding(24.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Text("Bitify", style = MaterialTheme.typography.headlineLarge)
            Text("Spotify account", style = MaterialTheme.typography.titleLarge)
            Text(account.message, Modifier.semantics { liveRegion = LiveRegionMode.Polite })
            when {
                account.busy -> LinearProgressIndicator(Modifier.fillMaxWidth())
                account.waiting -> OutlinedButton(onClick = { account.cancel() }) { Text("Cancel") }
                account.storageError -> Button(onClick = account::load) { Text("Retry") }
                account.expiry != null -> {
                    Text("Local token expiry: " + DateFormat.getDateTimeInstance().format(Date(account.expiry!!)))
                    Button(onClick = account::refresh) { Text("Refresh session") }
                }
                else -> {
                    Text("Bitify’s client ID is filled in. Change it only if you use your own Spotify developer app.")
                    OutlinedTextField(
                        value = account.clientId, onValueChange = { account.clientId = it.trim().take(129) },
                        label = { Text("Spotify client ID") }, singleLine = true, modifier = Modifier.fillMaxWidth()
                    )
                    Button(onClick = connect, enabled = account.clientId.matches(Regex("[a-zA-Z0-9_-]{1,128}")),
                        modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) { Text("Connect Spotify") }
                }
            }
            if (!account.busy && (account.expiry != null || account.storageError)) {
                OutlinedButton(onClick = { confirm = true }) { Text("Disconnect") }
            }
        }
    }
    if (confirm) {
        AlertDialog(
            onDismissRequest = { confirm = false },
            title = { Text("Disconnect Spotify?") },
            text = { Text("This removes your saved session from this device only.") },
            confirmButton = {
                TextButton(onClick = { confirm = false; account.disconnect() }) { Text("Disconnect") }
            },
            dismissButton = { TextButton(onClick = { confirm = false }) { Text("Cancel") } }
        )
    }
}
