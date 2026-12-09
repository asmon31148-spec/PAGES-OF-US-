package com.pagesofus.app

import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.net.Uri
import android.os.Handler
import android.os.Looper
import java.nio.ByteBuffer
import kotlin.math.ceil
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

                // Preserve 720p/1080p HD quality targeting <= 88 MB when fallback transcode is used
                val durationSec = readDurationSeconds(inputPath)
                val targetTotalBps = (88.0 * 1024.0 * 1024.0 * 8.0) / durationSec
                val targetVideoBitrate = (targetTotalBps - 128_000.0)
                    .toInt()
                    .coerceIn(1_200_000, 4_500_000)
                val effectiveHeight = if (durationSec > 360.0) 720 else targetHeight.coerceAtLeast(720)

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

    /**
     * Losslessly splits a large video (> 90 MB) into keyframe-aligned parts
     * <= [maxPartBytes] each using MediaExtractor + MediaMuxer (zero re-encoding,
     * 100% original resolution & quality).
     */
    fun splitVideo(
        context: Context,
        inputPath: String,
        maxPartBytes: Long,
        channel: MethodChannel?,
        result: MethodChannel.Result,
    ) {
        val mainHandler = Handler(Looper.getMainLooper())
        Thread {
            val outPaths = mutableListOf<String>()
            try {
                val inputFile = File(inputPath)
                if (!inputFile.exists() || inputFile.length() <= maxPartBytes) {
                    mainHandler.post { result.success(listOf(inputPath)) }
                    return@Thread
                }

                val retriever = MediaMetadataRetriever()
                var totalDurationUs = 0L
                var rotation = 0
                try {
                    retriever.setDataSource(inputPath)
                    val durMs = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L
                    totalDurationUs = durMs * 1000L
                    rotation = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull() ?: 0
                } finally {
                    try { retriever.release() } catch (_: Exception) {}
                }

                if (totalDurationUs <= 0L) {
                    mainHandler.post { result.success(null) }
                    return@Thread
                }

                val safeTarget = (maxPartBytes * 0.88).toLong().coerceAtLeast(20L * 1024L * 1024L)
                val partCount = ceil(inputFile.length().toDouble() / safeTarget.toDouble()).toInt().coerceIn(2, 12)
                val sliceUs = totalDurationUs / partCount
                val ts = System.currentTimeMillis()

                // Compute exact keyframe start timestamps so adjacent parts never drop or duplicate frames
                val extractorForSync = MediaExtractor()
                var videoTrackIdx = -1
                try {
                    extractorForSync.setDataSource(inputPath)
                    for (i in 0 until extractorForSync.trackCount) {
                        val fmt = extractorForSync.getTrackFormat(i)
                        if (fmt.getString(MediaFormat.KEY_MIME)?.startsWith("video/") == true) {
                            videoTrackIdx = i
                            break
                        }
                    }
                    if (videoTrackIdx < 0) {
                        mainHandler.post { result.success(null) }
                        return@Thread
                    }
                    extractorForSync.selectTrack(videoTrackIdx)
                } finally {
                    if (videoTrackIdx < 0) {
                        try { extractorForSync.release() } catch (_: Exception) {}
                    }
                }

                val boundaries = mutableListOf<Long>(0L)
                for (p in 1 until partCount) {
                    val approxUs = p * sliceUs
                    extractorForSync.seekTo(approxUs, MediaExtractor.SEEK_TO_NEXT_SYNC)
                    val syncUs = extractorForSync.sampleTime
                    if (syncUs > boundaries.last() && syncUs < totalDurationUs - 1_000_000L) {
                        boundaries.add(syncUs)
                    }
                }
                boundaries.add(totalDurationUs + 500_000L)
                try { extractorForSync.release() } catch (_: Exception) {}

                val buffer = ByteBuffer.allocate(2 * 1024 * 1024)
                val bufferInfo = MediaCodec.BufferInfo()

                for (p in 0 until boundaries.size - 1) {
                    val startUs = boundaries[p]
                    val endUs = boundaries[p + 1]
                    val outFile = File(context.cacheDir, "pou_part_${p}_$ts.mp4")
                    if (outFile.exists()) outFile.delete()

                    val extractor = MediaExtractor()
                    var muxer: MediaMuxer? = null
                    try {
                        extractor.setDataSource(inputPath)
                        muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
                        if (rotation != 0) {
                            muxer.setOrientationHint(rotation)
                        }

                        val trackMap = HashMap<Int, Int>()
                        for (i in 0 until extractor.trackCount) {
                            val fmt = extractor.getTrackFormat(i)
                            val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
                            if (mime.startsWith("video/") || mime.startsWith("audio/")) {
                                extractor.selectTrack(i)
                                trackMap[i] = muxer.addTrack(fmt)
                            }
                        }

                        if (trackMap.isEmpty()) {
                            throw IllegalStateException("No compatible tracks")
                        }

                        muxer.start()
                        extractor.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)

                        var actualStartUs = -1L
                        while (true) {
                            val trackIdx = extractor.sampleTrackIndex
                            if (trackIdx < 0) break
                            val sampleTimeUs = extractor.sampleTime
                            if (sampleTimeUs >= endUs) break

                            if (!trackMap.containsKey(trackIdx)) {
                                extractor.advance()
                                continue
                            }

                            if (actualStartUs < 0L) {
                                actualStartUs = sampleTimeUs
                            }

                            val sampleSize = extractor.readSampleData(buffer, 0)
                            if (sampleSize < 0) break

                            val ptsUs = (sampleTimeUs - actualStartUs).coerceAtLeast(0L)
                            bufferInfo.offset = 0
                            bufferInfo.size = sampleSize
                            bufferInfo.presentationTimeUs = ptsUs
                            bufferInfo.flags = extractor.sampleFlags

                            muxer.writeSampleData(trackMap[trackIdx]!!, buffer, bufferInfo)
                            extractor.advance()
                        }

                        muxer.stop()
                        outPaths.add(outFile.absolutePath)

                        val pct = (((p + 1).toDouble() / (boundaries.size - 1).toDouble()) * 100.0).toInt().coerceIn(1, 100)
                        mainHandler.post {
                            channel?.invokeMethod("onCompressionProgress", pct)
                        }
                    } finally {
                        try { muxer?.release() } catch (_: Exception) {}
                        try { extractor.release() } catch (_: Exception) {}
                    }
                }

                // Verify every part is safely under 96 MB
                if (outPaths.any { File(it).length() > 96L * 1024L * 1024L }) {
                    outPaths.forEach { try { File(it).delete() } catch (_: Exception) {} }
                    mainHandler.post { result.success(null) }
                    return@Thread
                }

                mainHandler.post { result.success(outPaths) }
            } catch (_: Exception) {
                outPaths.forEach { try { File(it).delete() } catch (_: Exception) {} }
                mainHandler.post { result.success(null) }
            }
        }.start()
    }
}
