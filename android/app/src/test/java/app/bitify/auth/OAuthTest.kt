package app.bitify.auth

import org.junit.Assert.*
import org.junit.Test

class OAuthTest {
    @Test fun androidClientAndCallback() {
        val attempt = Attempt(ANDROID_CLIENT_ID, 0)
        assertTrue(attempt.url.contains("client_id=78009b9f1faa407bad8ff4372fa2e168&"))
        assertTrue(attempt.url.contains("redirect_uri=bitify-login%3A%2F%2Fcallback&"))
        val request = attempt.redeem("$REDIRECT?state=${attempt.state}&code=test", 1)
        assertTrue(request.contains("client_id=$ANDROID_CLIENT_ID&"))
    }

    @Test fun pkceAndExchange() {
        val attempt = Attempt("demo", 0)
        assertEquals(43, attempt.verifier.length)
        assertNotEquals(attempt.state, Attempt("demo", 0).state)
        assertTrue(attempt.url.contains("code_challenge_method=S256"))
        assertFalse(attempt.url.contains(attempt.verifier))
        assertEquals("E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM",
            challenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"))
        val link = "$REDIRECT?state=${attempt.state}&code=a%2Bb"
        val form = attempt.redeem(link, 1)
        assertTrue(form.contains("code=a%2Bb"))
        assertTrue(form.contains("code_verifier=${attempt.verifier}"))
        assertFalse(form.contains("client_secret"))
        assertThrows(IllegalArgumentException::class.java) { attempt.redeem(link, 2) }
    }

    @Test fun rejectsInvalidCallbacks() {
        val a = Attempt("demo", 0)
        val link = "$REDIRECT?state=${a.state}&code=test"
        for (bad in listOf(link.replace("callback", "other"), "$link&code=x",
            "$link&%73tate=x", "$link&error=denied", "$link#fragment",
            link.replace(a.state, "other"), "$REDIRECT?state=${a.state}&code=")) {
            assertThrows(IllegalArgumentException::class.java) { a.redeem(bad, 1) }
        }
        assertThrows(IllegalArgumentException::class.java) { a.redeem(link, TIMEOUT) }
    }

    @Test fun denialConsumesAttempt() {
        val a = Attempt("demo", 0)
        val base = "$REDIRECT?state=${a.state}"
        assertThrows(Denied::class.java) { a.redeem("$base&error=access_denied", 1) }
        assertThrows(IllegalArgumentException::class.java) { a.redeem("$base&code=x", 2) }
    }

    @Test fun refreshRotationAndStorage() {
        val body = """{"access_token":"new","expires_in":3600}"""
        val token = parseSession("demo", body, "keep", 100)
        assertEquals("keep", token.refresh)
        assertEquals(3600100L, token.expiry)
        assertEquals(token.encode(), Session.decode(token.encode()).encode())
        val rotated = body.replace("}", ""","refresh_token":"changed"}""")
        assertEquals("changed", parseSession("demo", rotated, "old", 0).refresh)
        assertThrows(IllegalArgumentException::class.java) { parseSession("demo", body, null, 0) }
        assertThrows(IllegalArgumentException::class.java) {
            parseSession("demo", body.replace("3600", "-1"), "old", 0)
        }
    }
}
