package app.bitify.auth

import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URI
import java.net.URLDecoder
import java.net.URLEncoder
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.Base64

const val ANDROID_CLIENT_ID = "78009b9f1faa407bad8ff4372fa2e168"
const val REDIRECT = "bitify-login://callback"
const val TIMEOUT = 180_000L
private val random = SecureRandom()
private val base64 = Base64.getUrlEncoder().withoutPadding()
private fun nonce() = base64.encodeToString(ByteArray(32).also(random::nextBytes))
fun challenge(verifier: String): String =
    base64.encodeToString(MessageDigest.getInstance("SHA-256").digest(verifier.toByteArray()))

private fun form(vararg fields: Pair<String, String>) =
    fields.joinToString("&") { (key, value) -> "$key=${URLEncoder.encode(value, "UTF-8")}" }

class Denied : Exception()
class InvalidGrant : Exception()

class Attempt(val id: String, private val started: Long) {
    val state = nonce()
    val verifier = nonce()
    private var consumed = false
    val url = "https://accounts.spotify.com/authorize?" + form(
        "client_id" to id, "response_type" to "code", "redirect_uri" to REDIRECT,
        "state" to state, "code_challenge_method" to "S256", "code_challenge" to challenge(verifier)
    )

    // Called only on the main thread. Invalid links cannot consume a valid attempt.
    fun redeem(link: String, now: Long): String {
        require(!consumed && now - started in 0 until TIMEOUT)
        require(link.startsWith("$REDIRECT?") && '#' !in link)
        val fields = mutableMapOf<String, String>()
        for (part in link.substringAfter('?').split('&')) {
            val key = URLDecoder.decode(part.substringBefore('='), "UTF-8")
            val value = URLDecoder.decode(part.substringAfter('=', ""), "UTF-8")
            require(fields.put(key, value) == null)
        }
        require(fields["state"] == state)
        require(("code" in fields) xor ("error" in fields))
        if ("error" in fields) {
            consumed = true
            throw Denied()
        }
        val code = requireNotNull(fields["code"]).also { require(it.isNotBlank()) }
        consumed = true
        return form("grant_type" to "authorization_code", "client_id" to id,
            "code" to code, "redirect_uri" to REDIRECT, "code_verifier" to verifier)
    }
}

class Session(val id: String, val access: String, val refresh: String, val expiry: Long) {
    init {
        require(id.isNotBlank() && access.isNotBlank() && refresh.isNotBlank() && expiry > 0)
    }

    fun refreshForm() = form("grant_type" to "refresh_token", "client_id" to id, "refresh_token" to refresh)
    fun encode(): String = JSONObject().put("id", id).put("access", access)
        .put("refresh", refresh).put("expiry", expiry).toString()

    companion object {
        fun decode(raw: String): Session {
            val json = JSONObject(raw)
            return Session(json.getString("id"), json.getString("access"),
                json.getString("refresh"), json.getLong("expiry"))
        }
    }
}

fun parseSession(id: String, body: String, old: String?, now: Long): Session {
    val json = JSONObject(body)
    val seconds = json.getLong("expires_in")
    require(seconds in 1..Int.MAX_VALUE.toLong())
    val refresh = if (json.has("refresh_token")) json.get("refresh_token") as String else requireNotNull(old)
    return Session(id, json.get("access_token") as String, refresh, now + seconds * 1000)
}

fun exchange(id: String, request: String, old: String?): Session {
    val connection = URI("https://accounts.spotify.com/api/token").toURL().openConnection() as HttpURLConnection
    try {
        connection.instanceFollowRedirects = false
        connection.useCaches = false
        connection.connectTimeout = 15_000
        connection.readTimeout = 15_000
        connection.requestMethod = "POST"
        connection.doOutput = true
        connection.setRequestProperty("Content-Type", "application/x-www-form-urlencoded")
        connection.outputStream.use { it.write(request.toByteArray()) }
        if (connection.responseCode == 400) {
            val body = connection.errorStream?.bufferedReader()?.use { it.readText() }
            if (body != null && JSONObject(body).optString("error") == "invalid_grant") throw InvalidGrant()
        }
        check(connection.responseCode == 200)
        val body = connection.inputStream.bufferedReader().use { it.readText() }
        return parseSession(id, body, old, System.currentTimeMillis())
    } finally {
        connection.disconnect()
    }
}
