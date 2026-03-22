package com.example.autobookkeeping

import android.app.Notification
import android.content.Context
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.security.MessageDigest
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.UUID
import kotlin.math.min

class PaymentNotificationListenerService : NotificationListenerService() {
    override fun onListenerConnected() {
        super.onListenerConnected()
        markListenerState(this, connected = true)
        Log.d(TAG, "Notification listener connected")
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        markListenerState(this, connected = false)
        Log.w(TAG, "Notification listener disconnected")
    }

    override fun onDestroy() {
        markListenerState(this, connected = false)
        super.onDestroy()
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val packageName = sbn.packageName ?: return
        if (packageName !in supportedPackages) {
            return
        }

        val extras = sbn.notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString().orEmpty()
        val subText = extras.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString().orEmpty()
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString().orEmpty()
        val combinedText = listOf(title, text, subText, bigText)
            .filter { it.isNotBlank() }
            .distinct()
            .joinToString(" | ")

        Log.d(
            TAG,
            "Notification posted pkg=$packageName title=${title.take(40)} body=${combinedText.take(160)}"
        )

        val parsed = parsePayment(packageName, title, combinedText, sbn.postTime) ?: return
        savePendingTransaction(this, parsed.toMap())
        Log.d(
            TAG,
            "Captured transaction pkg=$packageName merchant=${parsed.merchantName} amount=${parsed.amount}"
        )
    }

    data class ParsedPayment(
        val id: String,
        val source: String,
        val paymentChannel: String,
        val merchantName: String,
        val amount: Double,
        val occurredAt: String,
        val originalText: String,
        val packageName: String
    ) {
        fun toMap(): HashMap<String, Any> {
            return hashMapOf(
                "id" to id,
                "source" to source,
                "payment_channel" to paymentChannel,
                "merchant_name" to merchantName,
                "amount" to amount,
                "occurred_at" to occurredAt,
                "original_text" to originalText,
                "package_name" to packageName
            )
        }
    }

    companion object {
        private const val TAG = "AutoBookkeepingNL"
        private const val PREFS_NAME = "autobookkeeping_capture"
        private const val PREF_KEY_PENDING = "pending_transactions"
        private const val PREF_KEY_LISTENER_CONNECTED = "listener_connected"
        private const val PREF_KEY_LISTENER_CONNECTED_AT = "listener_connected_at"
        private const val PREF_KEY_INSTALLATION_ID = "installation_id"
        private const val MAX_CACHE_SIZE = 120

        private val paymentPackages = setOf(
            "com.tencent.mm",
            "com.eg.android.AlipayGphone"
        )

        private val commercePackages = setOf(
            "com.sankuai.meituan",
            "com.sankuai.meituan.takeoutnew",
            "com.dianping.v1",
            "me.ele"
        )

        private val supportedPackages = paymentPackages + commercePackages

        private val negativeHints = listOf(
            "退款",
            "收款到账",
            "免费提现",
            "红包",
            "转账收款",
            "收入",
            "已送达",
            "取餐",
            "骑手",
            "配送",
            "发消息",
            "已接单",
            "正在为您",
            "已出餐",
            "已完成评价"
        )

        private val positiveHints = listOf(
            "支付成功",
            "付款成功",
            "成功付款",
            "已支付",
            "支付了",
            "支出",
            "消费",
            "扫码付款",
            "扫码支付",
            "付款详情",
            "订单支付成功",
            "订单已支付",
            "支付完成",
            "付款完成",
            "实付",
            "支付金额",
            "订单金额",
            "向",
            "给"
        )

        private val amountPatterns = listOf(
            Regex("(?:￥|¥|RMB\\s?)(\\d+(?:\\.\\d{1,2})?)"),
            Regex("(\\d+(?:\\.\\d{1,2})?)元"),
            Regex("(?:实付|支付金额|订单金额|合计|总计)[:：]?\\s*(\\d+(?:\\.\\d{1,2})?)")
        )

        private val merchantPatterns = listOf(
            Regex("向(.+?)(?:付款|支付|消费)"),
            Regex("给(.+?)(?:付款|支付|消费)"),
            Regex("(?:付款给|支付给)(.+?)(?:￥|¥|\\d)"),
            Regex("(?:收款方|商户|商家|商户名称|店铺)[:：]\\s*([^|,，。;；]+)"),
            Regex("您的(.+?)(?:订单|外卖订单|美团订单)"),
            Regex("(.+?)(?:订单支付成功|订单已支付)")
        )

        fun isNotificationAccessGranted(context: Context): Boolean {
            val enabled = Settings.Secure.getString(
                context.contentResolver,
                "enabled_notification_listeners"
            ).orEmpty()
            return enabled.contains(context.packageName)
        }

        fun loadPendingTransactions(context: Context): List<HashMap<String, Any>> {
            val json = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(PREF_KEY_PENDING, "[]")
                .orEmpty()

            val result = mutableListOf<HashMap<String, Any>>()
            val array = JSONArray(json)
            for (index in 0 until array.length()) {
                val item = array.optJSONObject(index) ?: continue
                result.add(
                    hashMapOf(
                        "id" to item.optString("id"),
                        "source" to item.optString("source"),
                        "payment_channel" to item.optString("payment_channel"),
                        "merchant_name" to item.optString("merchant_name"),
                        "amount" to item.optDouble("amount"),
                        "occurred_at" to item.optString("occurred_at"),
                        "original_text" to item.optString("original_text"),
                        "package_name" to item.optString("package_name")
                    )
                )
            }
            return result
        }

        fun getOrCreateInstallationId(context: Context): String {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val existing = prefs.getString(PREF_KEY_INSTALLATION_ID, null)?.trim().orEmpty()
            if (existing.isNotBlank()) {
                return existing
            }

            val generated = UUID.randomUUID().toString()
            prefs.edit().putString(PREF_KEY_INSTALLATION_ID, generated).apply()
            Log.d(TAG, "Generated installation id=$generated")
            return generated
        }

        fun isListenerConnected(context: Context): Boolean {
            return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getBoolean(PREF_KEY_LISTENER_CONNECTED, false)
        }

        fun lastListenerConnectedAt(context: Context): Long? {
            val timestamp = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getLong(PREF_KEY_LISTENER_CONNECTED_AT, 0L)
            return timestamp.takeIf { it > 0 }
        }

        fun removeTransactions(context: Context, ids: List<String>) {
            if (ids.isEmpty()) {
                return
            }

            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val currentArray = JSONArray(prefs.getString(PREF_KEY_PENDING, "[]").orEmpty())
            val nextArray = JSONArray()

            for (index in 0 until currentArray.length()) {
                val item = currentArray.optJSONObject(index) ?: continue
                if (!ids.contains(item.optString("id"))) {
                    nextArray.put(item)
                }
            }

            prefs.edit().putString(PREF_KEY_PENDING, nextArray.toString()).apply()
        }

        private fun savePendingTransaction(context: Context, transaction: HashMap<String, Any>) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val currentArray = JSONArray(prefs.getString(PREF_KEY_PENDING, "[]").orEmpty())
            val existingIds = mutableSetOf<String>()
            val nextArray = JSONArray()

            for (index in 0 until currentArray.length()) {
                val item = currentArray.optJSONObject(index) ?: continue
                val id = item.optString("id")
                if (id.isNotBlank()) {
                    existingIds.add(id)
                }
                nextArray.put(item)
            }

            val newId = transaction["id"]?.toString().orEmpty()
            if (newId.isBlank() || existingIds.contains(newId)) {
                return
            }

            nextArray.put(JSONObject(transaction as Map<*, *>))

            val trimmedArray = JSONArray()
            val start = maxOf(0, nextArray.length() - MAX_CACHE_SIZE)
            for (index in start until nextArray.length()) {
                trimmedArray.put(nextArray.get(index))
            }

            prefs.edit().putString(PREF_KEY_PENDING, trimmedArray.toString()).apply()
        }

        private fun markListenerState(context: Context, connected: Boolean) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putBoolean(PREF_KEY_LISTENER_CONNECTED, connected)
                .apply()

            if (connected) {
                prefs.edit()
                    .putLong(PREF_KEY_LISTENER_CONNECTED_AT, System.currentTimeMillis())
                    .apply()
            }
        }

        private fun parsePayment(
            packageName: String,
            title: String,
            body: String,
            postTime: Long
        ): ParsedPayment? {
            val normalized = body.replace("\n", " ").trim()
            if (normalized.isBlank()) {
                return null
            }
            if (negativeHints.any { normalized.contains(it, ignoreCase = true) }) {
                Log.d(TAG, "Ignored by negative hint pkg=$packageName text=${normalized.take(160)}")
                return null
            }
            if (positiveHints.none { normalized.contains(it, ignoreCase = true) }) {
                Log.d(TAG, "Ignored by positive hint pkg=$packageName text=${normalized.take(160)}")
                return null
            }

            val amount = extractAmount(normalized) ?: return null
            val merchant = extractMerchant(title, normalized)
            val paymentChannel = inferPaymentChannel(packageName, normalized)
            val source = inferSource(packageName)
            val occurredAt = toIsoString(postTime)
            val signature = "$source|$paymentChannel|$merchant|$amount|$occurredAt"

            return ParsedPayment(
                id = generateId(signature),
                source = source,
                paymentChannel = paymentChannel,
                merchantName = merchant,
                amount = amount,
                occurredAt = occurredAt,
                originalText = normalized,
                packageName = packageName
            )
        }

        private fun extractAmount(text: String): Double? {
            amountPatterns.forEach { pattern ->
                val match = pattern.find(text)
                val amount = match?.groupValues?.getOrNull(1)?.toDoubleOrNull()
                if (amount != null && amount > 0) {
                    return amount
                }
            }
            return null
        }

        private fun extractMerchant(title: String, text: String): String {
            merchantPatterns.forEach { pattern ->
                val value = pattern.find(text)?.groupValues?.getOrNull(1)?.cleanMerchant()
                if (!value.isNullOrBlank()) {
                    return value
                }
            }

            val titleCandidate = title.cleanMerchant()
            if (titleCandidate.isNotBlank() && titleCandidate !in listOf("微信支付", "支付宝")) {
                return titleCandidate
            }

            val fallback = text
                .replace("微信支付", "")
                .replace("支付宝", "")
                .replace(
                    Regex(
                        "(?:支付成功|付款成功|成功付款|已支付|支付了|支出|消费|付款详情|扫码付款|扫码支付|￥|¥|\\d|元|\\|)"
                    ),
                    " "
                )
                .cleanMerchant()
            return when {
                fallback.isBlank() -> "未知商户"
                fallback.contains("你有一笔") -> "未知商户"
                fallback.contains("点击领取") -> "未知商户"
                fallback.contains("支付宝积分") -> "未知商户"
                fallback.contains("积分") -> "未知商户"
                else -> fallback
            }
        }

        private fun inferPaymentChannel(packageName: String, text: String): String {
            return when {
                text.contains("支付宝") -> "支付宝"
                text.contains("微信支付") || text.contains("微信") -> "微信支付"
                packageName == "com.tencent.mm" -> "微信支付"
                packageName == "com.eg.android.AlipayGphone" -> "支付宝"
                packageName in commercePackages -> "商户通知"
                else -> "未知渠道"
            }
        }

        private fun inferSource(packageName: String): String {
            return when (packageName) {
                "com.tencent.mm" -> "wechat_notification"
                "com.eg.android.AlipayGphone" -> "alipay_notification"
                "com.sankuai.meituan",
                "com.sankuai.meituan.takeoutnew" -> "meituan_notification"
                "com.dianping.v1" -> "dianping_notification"
                "me.ele" -> "eleme_notification"
                else -> "device_capture"
            }
        }

        private fun String.cleanMerchant(): String {
            return this
                .replace("\n", " ")
                .replace(Regex("\\s+"), " ")
                .replace(Regex("[：:|]"), " ")
                .trim()
                .take(min(length, 24))
        }

        private fun toIsoString(timestamp: Long): String {
            val formatter = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ssXXX", Locale.US)
            formatter.timeZone = TimeZone.getDefault()
            return formatter.format(Date(timestamp))
        }

        private fun generateId(input: String): String {
            val digest = MessageDigest.getInstance("SHA-256")
            val bytes = digest.digest(input.toByteArray(Charsets.UTF_8))
            val hex = bytes.joinToString("") { "%02x".format(it) }
            return UUID.nameUUIDFromBytes(hex.toByteArray()).toString()
        }
    }
}
