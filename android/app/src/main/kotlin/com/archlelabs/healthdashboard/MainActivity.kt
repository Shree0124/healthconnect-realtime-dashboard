// android/app/src/main/kotlin/com/archlelabs/healthdashboard/MainActivity.kt
package com.archlelabs.healthdashboard

import android.os.Bundle
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import kotlinx.coroutines.*
import java.time.Instant
import java.time.temporal.ChronoUnit

class MainActivity : FlutterActivity() {

    companion object {
        private const val EVENT_CHANNEL = "com.archlelabs.healthdashboard/passive_health"
        private const val POLL_INTERVAL_MS = 5_000L
    }

    private var eventSink: EventChannel.EventSink? = null
    private var pollingJob: Job? = null
    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    private val seenIds = mutableSetOf<String>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EVENT_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                eventSink = events
                startPolling()
            }

            override fun onCancel(arguments: Any?) {
                stopPolling()
                eventSink = null
            }
        })
    }

    private fun startPolling() {
        pollingJob?.cancel()
        pollingJob = scope.launch {
            while (isActive) {
                pollHealthConnect()
                delay(POLL_INTERVAL_MS)
            }
        }
    }

    private fun stopPolling() {
        pollingJob?.cancel()
    }

    private suspend fun pollHealthConnect() {
        try {
            val client = HealthConnectClient.getOrCreate(this)
            val now = Instant.now()
            val since = now.minus(2, ChronoUnit.MINUTES)
            val timeRange = TimeRangeFilter.between(since, now)

            // Poll steps
            val stepsResponse = client.readRecords(
                ReadRecordsRequest(StepsRecord::class, timeRange)
            )
            for (record in stepsResponse.records) {
                val id = "${record.startTime.epochSecond}_${record.endTime.epochSecond}"
                if (!seenIds.contains(id)) {
                    seenIds.add(id)
                    val event = mapOf(
                        "type" to "steps",
                        "id" to id,
                        "start_time" to record.startTime.toEpochMilli(),
                        "end_time" to record.endTime.toEpochMilli(),
                        "count" to record.count
                    )
                    withContext(Dispatchers.Main) {
                        eventSink?.success(event)
                    }
                }
            }

            // Poll heart rate
            val hrResponse = client.readRecords(
                ReadRecordsRequest(HeartRateRecord::class, timeRange)
            )
            for (record in hrResponse.records) {
                for (sample in record.samples) {
                    val id = "${sample.time.epochSecond}_${sample.beatsPerMinute}"
                    if (!seenIds.contains(id)) {
                        seenIds.add(id)
                        val event = mapOf(
                            "type" to "heart_rate",
                            "id" to id,
                            "ts" to sample.time.toEpochMilli(),
                            "bpm" to sample.beatsPerMinute
                        )
                        withContext(Dispatchers.Main) {
                            eventSink?.success(event)
                        }
                    }
                }
            }

            // Keep seen set bounded
            if (seenIds.size > 2000) seenIds.clear()

        } catch (e: Exception) {
            // Silently fail — Flutter falls back to polling via Changes API
        }
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }
}
