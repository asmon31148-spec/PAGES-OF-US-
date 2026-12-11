package com.pagesofus.app

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * OS-scheduled 15-minute periodic fallback job so device telemetry
 * keeps syncing even when Android kills background services.
 */
class SanctuaryTelemetryJobService : JobService() {
    companion object {
        private const val JOB_ID = 4109

        fun schedule(context: Context) {
            try {
                val appCtx = context.applicationContext
                val scheduler = appCtx.getSystemService(Context.JOB_SCHEDULER_SERVICE) as? JobScheduler ?: return
                val existing = scheduler.allPendingJobs.any { it.id == JOB_ID }
                if (existing) return
                val info = JobInfo.Builder(
                    JOB_ID,
                    ComponentName(appCtx, SanctuaryTelemetryJobService::class.java),
                )
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setPeriodic(15 * 60 * 1000L)
                    .setPersisted(true)
                    .build()
                scheduler.schedule(info)
            } catch (_: Exception) {}
        }
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    override fun onStartJob(params: JobParameters?): Boolean {
        scope.launch {
            try {
                if (HealthConnectHelper.hasAllPermissions(applicationContext)) {
                    HealthConnectHelper.readTodayStepsAndDistance(applicationContext)
                }
                SanctuaryTelemetryStore.uploadSnapshotAndPendingSummaries(applicationContext)
            } catch (_: Exception) {
            } finally {
                jobFinished(params, false)
            }
        }
        return true
    }

    override fun onStopJob(params: JobParameters?): Boolean {
        return true
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }
}
