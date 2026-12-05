package com.snake.engine.standalone

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PointF
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/** Regression test for the same bitmap vision code used by the live Accessibility service. */
@RunWith(AndroidJUnit4::class)
class LiveVisionSmokeTest {
    @Test
    fun floatingPanelRowsMapToTrajectoryAutoPlayAndAutoQueue() {
        assertEquals("trajectory", assistPanelActionForY(70f))
        assertEquals("auto_play", assistPanelActionForY(106f))
        assertEquals("auto_queue", assistPanelActionForY(142f))
        assertEquals(null, assistPanelActionForY(170f))
    }

    @Test
    fun floatingPanelDistinguishesTapsFromIntentionalDragsUsingPixelTouchSlop() {
        assertFalse(exceedsPanelTouchSlop(dxPx = 5f, dyPx = 7f, touchSlopPx = 12f))
        assertTrue(exceedsPanelTouchSlop(dxPx = 14f, dyPx = 2f, touchSlopPx = 12f))
        assertTrue(exceedsPanelTouchSlop(dxPx = 1f, dyPx = -15f, touchSlopPx = 12f))
    }

    @Test
    fun autoPlayWaitsForMovementAndStableBallPositionsBeforeNextShot() {
        val gate = BallSettleGate(requiredStableFrames = 3, minimumShotAgeMs = 2200L)
        gate.markShot(fingerprint = 100L, nowMs = 0L)

        assertFalse(gate.hasSettled(currentFingerprint = 101L, nowMs = 1000L))
        assertFalse(gate.hasSettled(currentFingerprint = 101L, nowMs = 1800L))
        assertTrue(gate.hasSettled(currentFingerprint = 101L, nowMs = 2300L))
        assertFalse(gate.hasSettled(currentFingerprint = 0L, nowMs = 3000L))

        gate.markShot(fingerprint = 101L, nowMs = 3100L)
        assertFalse(gate.hasSettled(currentFingerprint = 101L, nowMs = 6000L))
        gate.reset()
        assertFalse(gate.hasSettled(currentFingerprint = 102L, nowMs = 7000L))
    }

    @Test
    fun queueLabelMatchingNormalizesSplitAndPunctuatedLabelsButRejectsGenericButtons() {
        assertEquals("find opponent", normalizeQueueLabel("Find\nOpponent!"))
        assertEquals("quick play", normalizeQueueLabel("Quick-Play"))
        assertEquals("join table", normalizeQueueLabel("JOIN   TABLE"))

        assertTrue(isExplicitQueueLabel("find opponent", false))
        assertTrue(isExplicitQueueLabel("quick play", false))
        assertTrue(isExplicitQueueLabel("play carrom", true))
        assertFalse(isExplicitQueueLabel("play", false))
        assertFalse(isExplicitQueueLabel("play again", false))
        assertFalse(isExplicitQueueLabel("join", true))
    }

    @Test
    fun feltClassifierKeepsSaturatedObjectBallsOutOfTheTableMask() {
        assertTrue(isFeltTablePixel(Color.rgb(22, 108, 61)))
        assertTrue(isFeltTablePixel(Color.rgb(40, 80, 180)))
        assertFalse(isFeltTablePixel(Color.rgb(40, 100, 220)))
        assertFalse(isFeltTablePixel(Color.rgb(40, 180, 50)))
        assertFalse(isFeltTablePixel(Color.rgb(220, 42, 48)))
        assertFalse(isFeltTablePixel(Color.WHITE))
    }

    @Test
    fun ballPixelFilterIncludesBlackEightBallWithoutAcceptingDarkScreenBackground() {
        assertTrue(isBallCandidatePixel(Color.rgb(34, 35, 36)))
        assertFalse(isBallCandidatePixel(Color.rgb(18, 22, 28)))
        assertTrue(isBallCandidatePixel(Color.rgb(220, 42, 48)))
        assertTrue(isBallCandidatePixel(Color.rgb(40, 100, 220)))
        assertTrue(isBallCandidatePixel(Color.WHITE))
    }

    @Test
    fun syntheticPoolTableProducesMatchAndTrajectoryPaths() {
        val bitmap = Bitmap.createBitmap(520, 312, Bitmap.Config.ARGB_8888)
        try {
            val canvas = Canvas(bitmap)
            canvas.drawColor(Color.rgb(18, 22, 28))

            val felt = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.rgb(22, 108, 61) }
            canvas.drawRect(80f, 40f, 440f, 270f, felt)

            val pocketPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.rgb(8, 10, 12) }
            val pockets = listOf(
                PointF(84f, 46f), PointF(260f, 46f), PointF(436f, 46f),
                PointF(84f, 264f), PointF(260f, 264f), PointF(436f, 264f)
            )
            pockets.forEach { canvas.drawCircle(it.x, it.y, 8f, pocketPaint) }

            val ballOutline = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.rgb(15, 18, 20) }
            val cue = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
            val red = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.rgb(220, 42, 48) }
            val blue = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.rgb(40, 100, 220) }
            val eightBall = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.rgb(34, 35, 36) }
            val balls = listOf(
                Triple(180f, 150f, cue),
                Triple(305f, 105f, red),
                Triple(350f, 205f, blue),
                Triple(390f, 150f, eightBall)
            )
            balls.forEach { (x, y, paint) ->
                canvas.drawCircle(x, y, 8f, ballOutline)
                canvas.drawCircle(x, y, 7f, paint)
            }

            val result = GameAssistAccessibilityService.analyzeScreenshotForTest(bitmap)
            assertTrue("Geometry-based match detection should recognize the table and balls", result[0] >= 1f)
            assertTrue("The vision model should generate at least one trajectory path", result[1] >= 1f)
            assertTrue("Cue, colored balls, and the black 8-ball should be detected", result[2] >= 4f)
            assertTrue("Detection confidence should be non-zero", result[3] > 0.5f)
        } finally {
            bitmap.recycle()
        }
    }
}
