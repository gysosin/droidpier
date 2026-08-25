package io.github.shrey113.openandroiddex.companion

import android.app.Activity
import android.content.Intent
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.os.Bundle
import android.view.Choreographer
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import kotlin.math.abs

class StreamProbeActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        showMode(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        showMode(intent)
    }

    private fun showMode(intent: Intent) {
        val mode = StreamProbeMode.parse(intent.getStringExtra(EXTRA_MODE))
        setContentView(StreamProbeView(mode))
    }

    private inner class StreamProbeView(
        private val mode: StreamProbeMode,
    ) : View(this@StreamProbeActivity), Choreographer.FrameCallback {
        private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        private var lightBackground = false
        private var frameNumber = 0L
        private var firstFrameTimeNanos = 0L
        private var callbackPosted = false

        override fun onAttachedToWindow() {
            super.onAttachedToWindow()
            if (mode == StreamProbeMode.MOTION) postNextFrame()
        }

        override fun onDetachedFromWindow() {
            callbackPosted = false
            Choreographer.getInstance().removeFrameCallback(this)
            super.onDetachedFromWindow()
        }

        override fun doFrame(frameTimeNanos: Long) {
            callbackPosted = false
            if (!isAttachedToWindow || mode != StreamProbeMode.MOTION) return
            if (firstFrameTimeNanos == 0L) firstFrameTimeNanos = frameTimeNanos
            frameNumber += 1
            invalidate()
            postNextFrame()
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            if (mode == StreamProbeMode.LATENCY) {
                drawLatencyProbe(canvas)
            } else {
                drawMotionProbe(canvas)
            }
        }

        override fun onTouchEvent(event: MotionEvent): Boolean {
            if (mode == StreamProbeMode.LATENCY && event.actionMasked == MotionEvent.ACTION_DOWN) {
                lightBackground = !lightBackground
                invalidate()
            }
            return true
        }

        private fun drawLatencyProbe(canvas: Canvas) {
            val background = if (lightBackground) Color.WHITE else Color.BLACK
            val inverse = if (lightBackground) Color.BLACK else Color.WHITE
            canvas.drawColor(background)
            paint.color = inverse
            canvas.drawRect(0f, 0f, width.toFloat(), PROBE_BAR_HEIGHT_PX, paint)
        }

        private fun drawMotionProbe(canvas: Canvas) {
            canvas.drawColor(Color.BLACK)
            val elapsedSeconds = if (firstFrameTimeNanos == 0L) {
                0f
            } else {
                (System.nanoTime() - firstFrameTimeNanos) / 1_000_000_000f
            }
            val maxX = (width - BOX_SIZE_PX).coerceAtLeast(1f)
            val maxY = (height - BOX_SIZE_PX).coerceAtLeast(1f)
            val x = reflectedPosition(elapsedSeconds * 540f, maxX)
            val y = reflectedPosition(elapsedSeconds * 360f, maxY)

            paint.color = Color.rgb(124, 77, 255)
            canvas.drawRect(x, y, x + BOX_SIZE_PX, y + BOX_SIZE_PX, paint)
            paint.color = Color.WHITE
            paint.textSize = 48f
            canvas.drawText(frameNumber.toString(), 32f, height - 40f, paint)
        }

        private fun reflectedPosition(distance: Float, limit: Float): Float {
            val period = limit * 2f
            val phase = distance % period
            return limit - abs(limit - phase)
        }

        private fun postNextFrame() {
            if (callbackPosted) return
            callbackPosted = true
            Choreographer.getInstance().postFrameCallback(this)
        }
    }

    private companion object {
        const val EXTRA_MODE = "mode"
        const val BOX_SIZE_PX = 200f
        const val PROBE_BAR_HEIGHT_PX = 24f
    }
}
