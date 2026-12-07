package com.pagesofus.app

import android.content.Context
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.Presentation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean

object VideoCompressor {
    private var activeTransformer: Transformer? = null

    private fun readDurationSeconds(inputPath: String): Double {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(inputPath)
            val ms = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                ?.toLongOrNull() ?: 60_000L
            (ms / 1000.0).coerceAtLeast(1.0)
        } catch (_: Exception) {
            60.0
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {}
        }
    }

    @OptIn(UnstableApi::class)
    fun compressVideo(
        context: Context,
        inputPath: String,
        targetHeight: Int,
        channel: MethodChannel?,
        result: MethodChannel.Result,
    ) {
        val mainHandler = Handler(Looper.getMainLooper())
        val finished = AtomicBoolean(false)

        fun finishOnce(path: String?) {
            if (finished.compareAndSet(false, true)) {
                activeTransformer = null
                mainHandler.post { result.success(path) }
            }
        }

        mainHandler.post {
            try {
                val inputFile = File(inputPath)
                if (!inputFile.exists()) {
                    finishOnce(null)
                    return@post
                }

                // Compute duration-aware bitrate targeting <= 75 MB output
                // so even 8-15 minute videos fit comfortably under Cloudinary's 100 MB cap.
                val durationSec = readDurationSeconds(inputPath)
                val targetTotalBps = (75.0 * 1024.0 * 1024.0 * 8.0) / durationSec
                val targetVideoBitrate = (targetTotalBps - 96_000.0)
                    .toInt()
                    .coerceIn(350_000, 2_200_000)
                val effectiveHeight = if (durationSec > 360.0) 540 else targetHeight

                val outFile = File(
                    context.cacheDir,
                    "pou_cmp_${System.currentTimeMillis()}.mp4"
                )
                if (outFile.exists()) {
                    outFile.delete()
                }

                val mediaItem = MediaItem.fromUri(Uri.fromFile(inputFile))
                val effects = Effects(
                    emptyList(),
                    listOf(Presentation.createForHeight(effectiveHeight))
                )
                val editedItem = EditedMediaItem.Builder(mediaItem)
                    .setEffects(effects)
                    .build()

                val encoderFactory = DefaultEncoderFactory.Builder(context)
                    .setRequestedVideoEncoderSettings(
                        VideoEncoderSettings.Builder()
                            .setBitrate(targetVideoBitrate)
                            .build()
                    )
                    .build()

                val transformer = Transformer.Builder(context)
                    .setEncoderFactory(encoderFactory)
                    .setVideoMimeType(MimeTypes.VIDEO_H264)
                    .setAudioMimeType(MimeTypes.AUDIO_AAC)
                    .addListener(object : Transformer.Listener {
                        override fun onCompleted(
                            composition: Composition,
                            exportResult: ExportResult
                        ) {
                            finishOnce(outFile.absolutePath)
                        }

                        override fun onError(
                            composition: Composition,
                            exportResult: ExportResult,
                            exportException: ExportException
                        ) {
                            try {
                                if (outFile.exists()) outFile.delete()
                            } catch (_: Exception) {}
                            finishOnce(null)
                        }
                    })
                    .build()

                activeTransformer = transformer
                transformer.start(editedItem, outFile.absolutePath)

                val progressHolder = ProgressHolder()
                val poller = object : Runnable {
                    override fun run() {
                        if (finished.get()) return
                        try {
                            val state = transformer.getProgress(progressHolder)
                            if (state != Transformer.PROGRESS_STATE_NOT_STARTED &&
                                progressHolder.progress in 0..100
                            ) {
                                channel?.invokeMethod(
                                    "onCompressionProgress",
                                    progressHolder.progress
                                )
                            }
                        } catch (_: Exception) {}
                        if (!finished.get()) {
                            mainHandler.postDelayed(this, 250)
                        }
                    }
                }
                mainHandler.postDelayed(poller, 250)
            } catch (_: Exception) {
                finishOnce(null)
            }
        }
    }
}
