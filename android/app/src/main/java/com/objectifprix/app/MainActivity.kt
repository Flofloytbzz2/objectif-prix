package com.objectifprix.app

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.CloudSync
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Savings
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.security.MessageDigest
import java.security.SecureRandom
import java.time.Instant
import java.util.Base64

private val Night = Color(0xFF0A0E1A)
private val Panel = Color(0xFF121829)
private val Panel2 = Color(0xFF1A2340)
private val Mint = Color(0xFF2DE2B1)
private val Purple = Color(0xFF7C5CFF)
private val Ink = Color(0xFFEAF0FF)
private val Muted = Color(0xFF8390B0)

data class GoalItem(
    val id: String = java.util.UUID.randomUUID().toString(),
    val name: String,
    val url: String = "",
    val price: Double? = null,
    val saved: Double = 0.0,
    val monthly: Double = 0.0,
    val alertBelow: Double = 0.0,
    val currency: String = "EUR",
    val lastCheck: String? = null,
    val lastAttempt: String? = null,
    val lastError: String? = null,
    val alertedPrice: Double? = null,
    val history: JSONArray = JSONArray(),
    val log: JSONArray = JSONArray(),
    val updatedAt: String = Instant.now().toString(),
    val deleted: Boolean = false
) {
    fun payload() = JSONObject().apply {
        put("id", id); put("name", name); put("url", url)
        price?.let { put("price", it) }
        put("saved", saved); put("monthly", monthly); put("alertBelow", alertBelow)
        put("currency", currency)
        lastCheck?.let { put("lastCheck", it) }
        lastAttempt?.let { put("lastAttempt", it) }
        lastError?.let { put("lastError", it) }
        alertedPrice?.let { put("alertedPrice", it) }
        put("history", history); put("log", log)
        put("updatedAt", updatedAt); put("deleted", deleted)
    }

    companion object {
        fun fromPayload(p: JSONObject) = GoalItem(
            id = p.optString("id"), name = p.optString("name", "Objectif"),
            url = p.optString("url"), price = if (p.isNull("price")) null else p.optDouble("price"),
            saved = p.optDouble("saved"), monthly = p.optDouble("monthly"),
            alertBelow = p.optDouble("alertBelow"), currency = p.optString("currency", "EUR"),
            lastCheck = p.optString("lastCheck").takeIf { it.isNotBlank() && it != "null" },
            lastAttempt = p.optString("lastAttempt").takeIf { it.isNotBlank() && it != "null" },
            lastError = p.optString("lastError").takeIf { it.isNotBlank() && it != "null" },
            alertedPrice = if (p.isNull("alertedPrice")) null else p.optDouble("alertedPrice"),
            history = p.optJSONArray("history") ?: JSONArray(),
            log = p.optJSONArray("log") ?: JSONArray(),
            updatedAt = p.optString("updatedAt", Instant.EPOCH.toString()),
            deleted = p.optBoolean("deleted")
        )
    }
}

class MainActivity : ComponentActivity() {
    private val prefs by lazy { getSharedPreferences("objectifprix", MODE_PRIVATE) }
    private var verifier: String? = null
    private var onAuthChanged: (() -> Unit)? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleCallback(intent)
        setContent {
            var signedIn by remember { mutableStateOf(!prefs.getString("access_token", null).isNullOrBlank()) }
            var email by remember { mutableStateOf(prefs.getString("email", "") ?: "") }
            var status by remember { mutableStateOf("Prêt") }
            var goals by remember { mutableStateOf(loadGoals()) }
            var showAdd by remember { mutableStateOf(false) }
            var newName by remember { mutableStateOf("") }
            var newUrl by remember { mutableStateOf("") }
            var busy by remember { mutableStateOf(false) }

            onAuthChanged = {
                signedIn = !prefs.getString("access_token", null).isNullOrBlank()
                email = prefs.getString("email", "") ?: ""
            }

            MaterialTheme(colorScheme = darkColorScheme(
                background = Night, surface = Panel, primary = Mint, secondary = Purple,
                onBackground = Ink, onSurface = Ink
            )) {
                Scaffold(containerColor = Night, floatingActionButton = {
                    FloatingActionButton(onClick = { showAdd = true }, containerColor = Mint, contentColor = Night) {
                        Icon(Icons.Default.Add, contentDescription = "Ajouter un objectif")
                    }
                }) { padding ->
                    Column(Modifier.fillMaxSize().padding(padding).padding(horizontal = 18.dp)) {
                        Spacer(Modifier.height(18.dp))
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) {
                                Text("OBJECTIF PRIX", color = Mint, style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold)
                                Text("Mes objectifs", color = Ink, style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold)
                            }
                            Icon(Icons.Default.Savings, null, tint = Mint, modifier = Modifier.size(34.dp))
                        }
                        Spacer(Modifier.height(18.dp))
                        Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(22.dp)) {
                            Column(Modifier.padding(16.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Column(Modifier.weight(1f)) {
                                        Text("Mon compte", color = Ink, fontWeight = FontWeight.SemiBold)
                                        Text(if (signedIn) email.ifBlank { "Connecté à Supabase" } else "Synchronise tes objectifs sur tes appareils", color = Muted, style = MaterialTheme.typography.bodySmall)
                                    }
                                    if (signedIn) {
                                        TextButton(onClick = {
                                            prefs.edit().remove("access_token").remove("refresh_token").remove("email").apply()
                                            signedIn = false; email = ""; status = "Déconnecté"
                                        }) { Text("Déconnexion", color = Mint) }
                                    }
                                }
                                if (!signedIn) {
                                    Spacer(Modifier.height(12.dp))
                                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                        Button(onClick = { startOAuth("google") }, modifier = Modifier.weight(1f)) { Text("Google") }
                                        OutlinedButton(onClick = { startOAuth("discord") }, modifier = Modifier.weight(1f)) { Text("Discord") }
                                    }
                                } else {
                                    Spacer(Modifier.height(8.dp))
                                    OutlinedButton(onClick = {
                                        if (!busy) {
                                            busy = true
                                            lifecycleScope.launch {
                                                status = runCatching { syncGoals(goals) }.fold(
                                                    onSuccess = { goals = it; saveGoals(it); "Synchronisé avec Supabase" },
                                                    onFailure = { "Erreur : ${it.message ?: "synchronisation impossible"}" }
                                                )
                                                busy = false
                                            }
                                        }
                                    }, enabled = !busy, modifier = Modifier.fillMaxWidth()) {
                                        Icon(Icons.Default.CloudSync, null); Spacer(Modifier.width(8.dp))
                                        Text(if (busy) "Synchronisation…" else "Synchroniser maintenant")
                                    }
                                }
                                Text(status, color = Muted, style = MaterialTheme.typography.labelSmall)
                            }
                        }
                        Spacer(Modifier.height(18.dp))
                        Text("${goals.count { !it.deleted }} objectif(s)", color = Muted, style = MaterialTheme.typography.labelLarge)
                        Spacer(Modifier.height(8.dp))
                        LazyColumn(verticalArrangement = Arrangement.spacedBy(12.dp), contentPadding = PaddingValues(bottom = 90.dp)) {
                            items(goals.filter { !it.deleted }, key = { it.id }) { goal ->
                                GoalCard(goal, onDelete = {
                                    val changed = goals.map { if (it.id == goal.id) it.copy(deleted = true, updatedAt = Instant.now().toString()) else it }
                                    goals = changed; saveGoals(changed)
                                    if (signedIn) lifecycleScope.launch { runCatching { syncGoals(changed) }.onSuccess { goals = it; saveGoals(it) } }
                                })
                            }
                            if (goals.none { !it.deleted }) item {
                                Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(20.dp)) {
                                    Text("Ajoute ton premier objectif avec le bouton +", color = Muted, modifier = Modifier.padding(22.dp))
                                }
                            }
                        }
                    }
                    if (showAdd) AlertDialog(
                        onDismissRequest = { showAdd = false },
                        title = { Text("Nouvel objectif") },
                        text = {
                            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                OutlinedTextField(newName, { newName = it }, label = { Text("Nom de l'objectif") }, singleLine = true)
                                OutlinedTextField(newUrl, { newUrl = it }, label = { Text("Lien du produit (facultatif)") }, singleLine = true)
                            }
                        },
                        confirmButton = {
                            TextButton(onClick = {
                                if (newName.isNotBlank()) {
                                    val changed = goals + GoalItem(name = newName.trim(), url = newUrl.trim())
                                    goals = changed; saveGoals(changed); showAdd = false; newName = ""; newUrl = ""
                                    if (signedIn) lifecycleScope.launch {
                                        status = runCatching { syncGoals(changed); "Objectif synchronisé" }.getOrElse { "Enregistré localement · synchro à réessayer" }
                                    }
                                }
                            }) { Text("Ajouter") }
                        },
                        dismissButton = { TextButton(onClick = { showAdd = false }) { Text("Annuler") } }
                    )
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleCallback(intent)
    }

    private fun startOAuth(provider: String) {
        val random = ByteArray(32).also { SecureRandom().nextBytes(it) }
        verifier = Base64.getUrlEncoder().withoutPadding().encodeToString(random)
        val challenge = Base64.getUrlEncoder().withoutPadding().encodeToString(
            MessageDigest.getInstance("SHA-256").digest(verifier!!.toByteArray())
        )
        val redirect = "objectifprix://auth-callback"
        val authUrl = "${BuildConfig.SUPABASE_URL}/auth/v1/authorize?provider=$provider" +
            "&redirect_to=${enc(redirect)}&code_challenge=${enc(challenge)}&code_challenge_method=s256"
        prefs.edit().putString("pkce_verifier", verifier).apply()
        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(authUrl)))
    }

    private fun handleCallback(intent: Intent?) {
        val uri = intent?.data ?: return
        if (uri.scheme != "objectifprix" || uri.host != "auth-callback") return
        val code = uri.getQueryParameter("code") ?: return
        val codeVerifier = verifier ?: prefs.getString("pkce_verifier", null)
        if (codeVerifier == null) return
        lifecycleScope.launch {
            runCatching {
                val result = withContext(Dispatchers.IO) {
                    requestJson(
                        "${BuildConfig.SUPABASE_URL}/auth/v1/token?grant_type=pkce", "POST",
                        JSONObject().put("auth_code", code).put("code_verifier", codeVerifier)
                    )
                }
                prefs.edit().putString("access_token", result.getString("access_token"))
                    .putString("refresh_token", result.getString("refresh_token"))
                    .putString("email", result.optJSONObject("user")?.optString("email", "") ?: "").apply()
                verifier = null
                prefs.edit().remove("pkce_verifier").apply()
                onAuthChanged?.invoke()
            }
        }
    }

    private fun enc(value: String) = URLEncoder.encode(value, Charsets.UTF_8.name())

    private fun loadGoals(): List<GoalItem> = runCatching {
        val array = JSONArray(prefs.getString("goals", "[]"))
        (0 until array.length()).map { GoalItem.fromPayload(array.getJSONObject(it)) }
    }.getOrDefault(emptyList())

    private fun saveGoals(items: List<GoalItem>) {
        prefs.edit().putString("goals", JSONArray().apply { items.forEach { put(it.payload()) } }.toString()).apply()
    }

    private suspend fun syncGoals(local: List<GoalItem>): List<GoalItem> = withContext(Dispatchers.IO) {
        var access = prefs.getString("access_token", null) ?: error("Connecte-toi d'abord")
        access = refreshAccessToken(access)
        val user = requestJson("${BuildConfig.SUPABASE_URL}/auth/v1/user", "GET", null, access)
        val userId = user.getString("id")
        val url = "${BuildConfig.SUPABASE_URL}/rest/v1/goal_records?select=user_id,goal_id,payload,updated_at,deleted&user_id=eq.$userId&order=updated_at.asc"
        val remoteRows = requestArray(url, "GET", null, access)
        val merged = local.associateBy { it.id }.toMutableMap()
        for (i in 0 until remoteRows.length()) {
            val row = remoteRows.getJSONObject(i)
            val remote = GoalItem.fromPayload(row.getJSONObject("payload"))
            val current = merged[remote.id]
            if (current == null || remote.updatedAt > current.updatedAt) merged[remote.id] = remote
        }
        val changed = merged.values.filter { item ->
            val remote = (0 until remoteRows.length()).map { remoteRows.getJSONObject(it) }
                .firstOrNull { it.optString("goal_id") == item.id }
            remote == null || item.updatedAt > GoalItem.fromPayload(remote.getJSONObject("payload")).updatedAt
        }
        if (changed.isNotEmpty()) {
            val rows = JSONArray().apply {
                changed.forEach { item ->
                    put(JSONObject().put("user_id", userId).put("goal_id", item.id)
                        .put("payload", item.payload()).put("updated_at", item.updatedAt).put("deleted", item.deleted))
                }
            }
            requestArray(
                "${BuildConfig.SUPABASE_URL}/rest/v1/goal_records?on_conflict=user_id,goal_id",
                "POST", rows, access, "resolution=merge-duplicates,return=minimal"
            )
        }
        merged.values.toList()
    }

    private fun refreshAccessToken(current: String): String {
        val refresh = prefs.getString("refresh_token", null) ?: return current
        val result = requestJson(
            "${BuildConfig.SUPABASE_URL}/auth/v1/token?grant_type=refresh_token", "POST",
            JSONObject().put("refresh_token", refresh)
        )
        val nextAccess = result.getString("access_token")
        prefs.edit().putString("access_token", nextAccess)
            .putString("refresh_token", result.optString("refresh_token", refresh)).apply()
        return nextAccess
    }

    private fun requestJson(url: String, method: String, body: JSONObject?, bearer: String? = null): JSONObject {
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.requestMethod = method
        connection.connectTimeout = 20000; connection.readTimeout = 20000
        connection.setRequestProperty("apikey", BuildConfig.SUPABASE_PUBLIC_KEY)
        bearer?.let { connection.setRequestProperty("Authorization", "Bearer $it") }
        if (body != null) {
            connection.doOutput = true; connection.setRequestProperty("Content-Type", "application/json")
            connection.outputStream.use { it.write(body.toString().toByteArray()) }
        }
        val code = connection.responseCode
        val stream = if (code in 200..299) connection.inputStream else connection.errorStream
        val text = stream.bufferedReader().use { it.readText() }
        connection.disconnect()
        if (code !in 200..299) error("Supabase $code : ${text.take(240)}")
        return if (text.isBlank()) JSONObject() else JSONObject(text)
    }

    private fun requestArray(url: String, method: String, body: JSONArray?, bearer: String, prefer: String? = null): JSONArray {
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.requestMethod = method
        connection.connectTimeout = 20000; connection.readTimeout = 20000
        connection.setRequestProperty("apikey", BuildConfig.SUPABASE_PUBLIC_KEY)
        connection.setRequestProperty("Authorization", "Bearer $bearer")
        prefer?.let { connection.setRequestProperty("Prefer", it) }
        if (body != null) {
            connection.doOutput = true; connection.setRequestProperty("Content-Type", "application/json")
            connection.outputStream.use { it.write(body.toString().toByteArray()) }
        }
        val code = connection.responseCode
        val stream = if (code in 200..299) connection.inputStream else connection.errorStream
        val text = stream.bufferedReader().use { it.readText() }
        connection.disconnect()
        if (code !in 200..299) error("Supabase $code : ${text.take(240)}")
        return if (text.isBlank()) JSONArray() else JSONArray(text)
    }
}

@Composable
private fun GoalCard(goal: GoalItem, onDelete: () -> Unit) {
    val progress = if ((goal.price ?: 0.0) > 0) (goal.saved / goal.price!!).coerceIn(0.0, 1.0).toFloat() else 0f
    Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(22.dp)) {
        Column(Modifier.padding(16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(goal.name, color = Ink, fontWeight = FontWeight.SemiBold)
                    if (goal.url.isNotBlank()) Text(Uri.parse(goal.url).host ?: goal.url, color = Muted, style = MaterialTheme.typography.labelSmall)
                }
                IconButton(onClick = onDelete) { Icon(Icons.Default.Delete, "Supprimer", tint = Muted) }
            }
            Spacer(Modifier.height(12.dp))
            LinearProgressIndicator(progress = { progress }, modifier = Modifier.fillMaxWidth(), color = Mint, trackColor = Panel2)
            Spacer(Modifier.height(8.dp))
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text(String.format("%.2f € économisés", goal.saved), color = Mint, style = MaterialTheme.typography.bodySmall)
                Text(goal.price?.let { String.format("%.2f €", it) } ?: "Prix à renseigner", color = Muted, style = MaterialTheme.typography.bodySmall)
            }
        }
    }
}
