package com.eb.sync_music

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import java.util.concurrent.Executors

/** Turns RGBA frames and a mono 16-bit soundtrack into an MP4, one frame at a time, off the main thread. */
class VideoWriter {
    private class Sample(val data: ByteArray, val timeUs: Long, val flags: Int)

    private val thread = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var codec: MediaCodec? = null
    private var muxer: MediaMuxer? = null
    private var width = 0
    private var height = 0
    private var fps = 30
    private var frames = 0
    private var videoTrack = -1
    private var audioTrack = -1
    private var audioFormat: MediaFormat? = null
    private var audio = listOf<Sample>()

    private fun run(result: MethodChannel.Result?, work: () -> Unit) {
        thread.execute {
            try {
                work()
                main.post { result?.success(null) }
            } catch (e: Throwable) {
                release()
                main.post { result?.error("VIDEO", e.toString(), null) }
            }
        }
    }

    fun start(path: String, width: Int, height: Int, fps: Int, sound: ByteArray, rate: Int, result: MethodChannel.Result) = run(result) {
        release()
        this.width = width
        this.height = height
        this.fps = fps
        encodeSound(sound, rate)
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
            setInteger(MediaFormat.KEY_BIT_RATE, 6_000_000)
            setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
            setInteger(MediaFormat.KEY_COLOR_STANDARD, MediaFormat.COLOR_STANDARD_BT709)
            setInteger(MediaFormat.KEY_COLOR_RANGE, MediaFormat.COLOR_RANGE_LIMITED)
            setInteger(MediaFormat.KEY_COLOR_TRANSFER, MediaFormat.COLOR_TRANSFER_SDR_VIDEO)
        }
        codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC).apply {
            configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            start()
        }
        muxer = MediaMuxer(path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    }

    fun frame(rgba: ByteArray, result: MethodChannel.Result) = run(result) {
        val codec = codec ?: error("not started")
        val index = nextInput(codec)
        val image = codec.getInputImage(index) ?: error("no input image")
        val planes = image.planes
        val (y, u, v) = Triple(planes[0].buffer, planes[1].buffer, planes[2].buffer)
        val yRow = planes[0].rowStride
        val yStep = planes[0].pixelStride
        val cRow = planes[1].rowStride
        val cStep = planes[1].pixelStride
        val line = ByteArray((width - 1) * yStep + 1)
        for (row in 0 until height) {
            var p = row * width * 4
            for (x in 0 until width) {
                val r = rgba[p].toInt() and 255
                val g = rgba[p + 1].toInt() and 255
                val b = rgba[p + 2].toInt() and 255
                line[x * yStep] = ((47 * r + 157 * g + 16 * b + 128 shr 8) + 16).toByte()
                p += 4
            }
            y.position(row * yRow)
            y.put(line)
        }
        for (row in 0 until height / 2) {
            var p = row * 2 * width * 4
            var o = row * cRow
            for (x in 0 until width / 2) {
                val r = rgba[p].toInt() and 255
                val g = rgba[p + 1].toInt() and 255
                val b = rgba[p + 2].toInt() and 255
                u.put(o, ((-26 * r - 86 * g + 112 * b + 128 shr 8) + 128).toByte())
                v.put(o, ((112 * r - 102 * g - 10 * b + 128 shr 8) + 128).toByte())
                p += 8
                o += cStep
            }
        }
        codec.queueInputBuffer(index, 0, width * height * 3 / 2, frames++ * 1_000_000L / fps, 0)
        drain(false)
    }

    fun finish(result: MethodChannel.Result) = run(result) {
        val codec = codec ?: error("not started")
        codec.queueInputBuffer(nextInput(codec), 0, 0, frames * 1_000_000L / fps, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
        drain(true)
        muxer!!.stop()
        release()
    }

    fun cancel(result: MethodChannel.Result?) = run(result) { release() }

    private fun nextInput(codec: MediaCodec): Int {
        repeat(500) {
            val index = codec.dequeueInputBuffer(10_000)
            if (index >= 0) return index
            drain(false)
        }
        error("the encoder stopped answering")
    }

    private fun drain(toEnd: Boolean) {
        val codec = codec!!
        val muxer = muxer!!
        val info = MediaCodec.BufferInfo()
        var idle = 0
        while (true) {
            val index = codec.dequeueOutputBuffer(info, if (toEnd) 10_000 else 0)
            if (index == MediaCodec.INFO_TRY_AGAIN_LATER) {
                if (!toEnd) return
                if (++idle > 500) error("the encoder never finished")
            } else if (index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                videoTrack = muxer.addTrack(codec.outputFormat)
                audioTrack = muxer.addTrack(audioFormat!!)
                muxer.start()
                writeSound()
            } else if (index >= 0) {
                if (info.size > 0 && info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0) {
                    muxer.writeSampleData(videoTrack, codec.getOutputBuffer(index)!!, info)
                }
                codec.releaseOutputBuffer(index, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
            }
        }
    }

    private fun writeSound() {
        for (s in audio) {
            val info = MediaCodec.BufferInfo().apply { set(0, s.data.size, s.timeUs, s.flags) }
            muxer!!.writeSampleData(audioTrack, ByteBuffer.wrap(s.data), info)
        }
        audio = listOf()
    }

    private fun encodeSound(pcm: ByteArray, rate: Int) {
        val format = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, rate, 1).apply {
            setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
            setInteger(MediaFormat.KEY_BIT_RATE, 128_000)
        }
        val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        try {
            codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
            val out = mutableListOf<Sample>()
            val info = MediaCodec.BufferInfo()
            var at = 0
            var sentEnd = false
            while (true) {
                if (!sentEnd) {
                    val i = codec.dequeueInputBuffer(5_000)
                    if (i >= 0) {
                        val buffer = codec.getInputBuffer(i)!!
                        val n = minOf(buffer.capacity() and 1.inv(), pcm.size - at)
                        buffer.put(pcm, at, n)
                        sentEnd = at + n >= pcm.size
                        codec.queueInputBuffer(i, 0, n, at / 2 * 1_000_000L / rate, if (sentEnd) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0)
                        at += n
                    }
                }
                val o = codec.dequeueOutputBuffer(info, 5_000)
                if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) audioFormat = codec.outputFormat
                if (o < 0) continue
                if (info.size > 0 && info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0) {
                    val data = ByteArray(info.size)
                    codec.getOutputBuffer(o)!!.apply { position(info.offset) }.get(data)
                    out += Sample(data, info.presentationTimeUs, info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM.inv())
                }
                codec.releaseOutputBuffer(o, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
            }
            audio = out
        } finally {
            codec.release()
        }
    }

    private fun release() {
        runCatching { codec?.release() }
        runCatching { muxer?.release() }
        codec = null
        muxer = null
        audioFormat = null
        audio = listOf()
        frames = 0
        videoTrack = -1
        audioTrack = -1
    }
}
