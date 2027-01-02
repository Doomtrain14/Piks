package com.piks.android.ui.components

import android.view.View
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material3.BottomSheetDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.SheetState
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.layout.positionInWindow
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.toSize
import androidx.compose.ui.window.Popup
import androidx.compose.ui.window.PopupPositionProvider
import androidx.compose.ui.window.PopupProperties
import androidx.compose.ui.zIndex
import com.piks.android.ui.theme.PiksThemeColors
import com.piks.android.viewmodel.ToastBannerState
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.abs
import kotlin.math.roundToInt

/** The toast to show, and the open pages and sheets that can show it. The one opened last is in front, so it does. */
@Stable
class PiksToasts(
    private val currentToast: State<ToastBannerState?>,
    val show: (message: String) -> Unit,
    val dismiss: (id: Long) -> Unit,
) {
    private val pages = mutableStateListOf<ToastPage>()

    internal fun toastFor(page: ToastPage): ToastBannerState? = currentToast.value.takeIf { pages.lastOrNull() === page }

    internal fun opened(page: ToastPage) {
        pages += page
    }

    internal fun closed(page: ToastPage) {
        pages -= page
    }
}

val LocalPiksToasts = staticCompositionLocalOf { PiksToasts(mutableStateOf(null), show = {}, dismiss = {}) }

/** One page or sheet, and where the controls are that its toasts must not cover, in window pixels. */
@Stable
internal class ToastPage {
    var bounds by mutableStateOf(Rect.Zero)
    var window: View? = null

    /** Top edge of a sheet. There is often room for a toast above it, where it covers nothing. */
    var sheetTop by mutableFloatStateOf(0f)

    /** Bars can come and go while a toast is showing, and it makes room for them. */
    val bars = mutableStateMapOf<Any, Rect>()

    /** Only looked at when a toast appears: it shouldn't hop around while the buttons scroll past it. */
    val buttons = HashMap<Any, Rect>()
}

private val LocalToastPage = staticCompositionLocalOf<ToastPage?> { null }

/**
 * How far the free spot nearest to the top or the bottom of [page] is from that edge, for a toast of this [height]. [free] is
 * what the system bars and the keyboard leave of the window; a half-open sheet reaches below it.
 */
internal fun toastDistance(
    page: Rect,
    free: Rect,
    bars: Collection<Rect>,
    buttons: Collection<Rect>,
    height: Float,
    atTop: Boolean,
): Float {
    val top = maxOf(page.top, free.top)
    val bottom = minOf(page.bottom, free.bottom)
    fun spotClearOf(controls: Collection<Rect>): Float {
        var spot = if (atTop) top else bottom
        for (control in if (atTop) controls.sortedBy { it.top } else controls.sortedByDescending { it.bottom }) {
            val covered = if (atTop) {
                control.bottom > spot && control.top < spot + height
            } else {
                control.top < spot && control.bottom > spot - height
            }
            if (covered) spot = if (atTop) control.bottom else control.top
        }
        return spot
    }
    val clearOfBars = spotClearOf(bars)
    val clearOfAll = spotClearOf(bars + buttons)
    // Where buttons fill the page, staying near the edge is better than ending up in the middle
    val spot = if (abs(clearOfAll - clearOfBars) > (bottom - top) * 0.4f) clearOfBars else clearOfAll
    return (if (atTop) spot - page.top else page.bottom - spot).coerceAtLeast(0f)
}

/** For a bar with controls at the edge of a page, such as its header. Toasts stay clear of it, also when it comes or goes. */
fun Modifier.toastsStayClear(): Modifier = reportToToasts { it.bars }

/** For a single important button. Toasts appear where they don't cover it. */
fun Modifier.toastsAvoid(): Modifier = reportToToasts { it.buttons }

private fun Modifier.reportToToasts(controls: (ToastPage) -> MutableMap<Any, Rect>): Modifier = composed {
    val page = LocalToastPage.current
    // Dialogs are windows of their own, in front of the page and its toasts
    if (page == null || page.window !== LocalView.current) return@composed Modifier
    val control = remember { Any() }
    DisposableEffect(page) { onDispose { controls(page).remove(control) } }
    Modifier.onGloballyPositioned {
        val bounds = it.boundsInWindow()
        if (bounds.isEmpty) controls(page).remove(control) else controls(page)[control] = bounds
    }
}

/**
 * A page that shows toasts itself while it's in front, clear of its bars and buttons. Pages that are forms or have their
 * buttons at the bottom show them [atTop].
 */
@Composable
fun PiksToastPage(
    modifier: Modifier = Modifier,
    atTop: Boolean = false,
    content: @Composable BoxScope.() -> Unit,
) {
    val toasts = LocalPiksToasts.current
    val page = remember { ToastPage() }
    page.window = LocalView.current
    DisposableEffect(toasts) {
        toasts.opened(page)
        onDispose { toasts.closed(page) }
    }
    Box(modifier.onGloballyPositioned { page.bounds = Rect(it.positionInWindow(), it.size.toSize()) }) {
        CompositionLocalProvider(LocalToastPage provides page) { content() }
        PiksToast(toasts.toastFor(page), page, atTop, toasts.dismiss)
    }
}

/** A bottom sheet that shows its own toasts, because those of the page behind it would be hidden. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PiksBottomSheet(
    onDismissRequest: () -> Unit,
    sheetState: SheetState = rememberModalBottomSheetState(),
    shape: Shape = BottomSheetDefaults.ExpandedShape,
    containerColor: Color = PiksThemeColors.current.surface,
    contentColor: Color = PiksThemeColors.current.ink,
    content: @Composable ColumnScope.() -> Unit,
) {
    val toasts = LocalPiksToasts.current
    val page = remember { ToastPage() }
    DisposableEffect(toasts) {
        toasts.opened(page)
        onDispose { toasts.closed(page) }
    }
    ModalBottomSheet(
        onDismissRequest = onDismissRequest,
        sheetState = sheetState,
        shape = shape,
        containerColor = containerColor,
        contentColor = contentColor,
        dragHandle = {
            Box(Modifier.onGloballyPositioned { page.sheetTop = it.positionInWindow().y }) { BottomSheetDefaults.DragHandle() }
        },
    ) {
        page.window = LocalView.current
        Box(Modifier.onGloballyPositioned { page.bounds = Rect(it.positionInWindow(), it.size.toSize()) }) {
            CompositionLocalProvider(LocalToastPage provides page) { Column(content = content) }
            val toast = toasts.toastFor(page)
            val roomAbove = page.sheetTop - WindowInsets.systemBars.getTop(LocalDensity.current)
            if (roomAbove > with(LocalDensity.current) { 84.dp.toPx() }) {
                ToastAboveSheet(toast, page, toasts.dismiss)
            } else {
                PiksToast(toast, page, atTop = false, toasts.dismiss)
            }
        }
    }
}

/** In a window of its own, because a sheet cuts off what is outside it. */
@Composable
private fun ToastAboveSheet(toast: ToastBannerState?, page: ToastPage, onDismiss: (Long) -> Unit) {
    val visible = remember { MutableTransitionState(false) }.apply { targetState = toast != null }
    val last = remember { arrayOfNulls<ToastBannerState>(1) }
    if (toast != null) last[0] = toast
    if (visible.isIdle && !visible.currentState) return
    Popup(
        popupPositionProvider = remember(page) {
            object : PopupPositionProvider {
                override fun calculatePosition(
                    anchorBounds: IntRect,
                    windowSize: IntSize,
                    layoutDirection: LayoutDirection,
                    popupContentSize: IntSize,
                ) = IntOffset(
                    x = (windowSize.width - popupContentSize.width) / 2,
                    y = page.sheetTop.roundToInt() - popupContentSize.height,
                )
            }
        },
        properties = PopupProperties(dismissOnBackPress = false, dismissOnClickOutside = false, clippingEnabled = false),
    ) {
        AnimatedVisibility(
            visibleState = visible,
            enter = fadeIn(tween(160)) + slideInVertically(tween(220)) { it / 3 },
            exit = fadeOut(tween(130)),
        ) {
            last[0]?.let { key(it.id) { PiksToastBanner(it, atTop = true, onDismiss) } }
        }
    }
}

@Composable
private fun BoxScope.PiksToast(toast: ToastBannerState?, page: ToastPage, atTop: Boolean, onDismiss: (Long) -> Unit) {
    val usualHeight = with(LocalDensity.current) { 66.dp.roundToPx() }
    var height by remember { mutableIntStateOf(usualHeight) }
    val distance by animatedToastDistance(toast, page, height, atTop)
    AnimatedContent(
        targetState = toast,
        contentKey = { it?.id },
        transitionSpec = {
            val fromEdge = { height: Int -> if (atTop) -height / 2 else height / 2 }
            (slideInVertically(tween(220), fromEdge) + fadeIn(tween(160)))
                .togetherWith(slideOutVertically(tween(180), fromEdge) + fadeOut(tween(130)))
                .using(SizeTransform(clip = false))
        },
        contentAlignment = if (atTop) Alignment.TopEnd else Alignment.BottomCenter,
        label = "toast",
        modifier = Modifier
            .align(if (atTop) Alignment.TopEnd else Alignment.BottomCenter)
            .zIndex(100f)
            .offset { IntOffset(0, (if (atTop) distance else -distance).roundToInt()) },
    ) { shown ->
        if (shown != null) {
            PiksToastBanner(shown, atTop, onDismiss, Modifier.onSizeChanged { height = it.height })
        }
    }
}

/** Follows controls that come and go while a toast is showing, such as the selection bar or the keyboard. */
@Composable
private fun animatedToastDistance(toast: ToastBannerState?, page: ToastPage, height: Int, atTop: Boolean): State<Float> {
    val last = remember { floatArrayOf(0f) }
    var placed by remember(toast?.id) { mutableStateOf(false) }
    if (toast != null) {
        val density = LocalDensity.current
        val bars = WindowInsets.systemBars
        val window = LocalView.current.rootView
        val free = Rect(
            left = 0f,
            top = bars.getTop(density).toFloat(),
            right = window.width.toFloat(),
            bottom = (window.height - maxOf(bars.getBottom(density), WindowInsets.ime.getBottom(density))).toFloat(),
        )
        val buttons = remember(toast.id) { page.buttons.values.toList() }
        last[0] = toastDistance(page.bounds, free, page.bars.values, buttons, height.toFloat(), atTop)
        LaunchedEffect(toast.id) {
            withFrameNanos { }
            placed = true
        }
    }
    return animateFloatAsState(
        targetValue = last[0],
        animationSpec = if (placed) spring(stiffness = Spring.StiffnessMediumLow) else snap(),
        label = "toastDistance",
    )
}

/** A message with an optional Undo button that counts down. Swiping it towards its edge dismisses it. */
@Composable
private fun PiksToastBanner(
    toast: ToastBannerState,
    atTop: Boolean,
    onDismiss: (Long) -> Unit,
    modifier: Modifier = Modifier,
) {
    val c = PiksThemeColors.current
    val scope = rememberCoroutineScope()
    val swipe = remember { Animatable(0f) }
    val swipedAway = with(LocalDensity.current) { 24.dp.toPx() }
    val onUndo = toast.onUndo.takeIf { toast.undoLabel != null }
    Surface(
        modifier = modifier
            .widthIn(max = 440.dp)
            .fillMaxWidth()
            .padding(horizontal = 14.dp, vertical = 8.dp)
            .offset { IntOffset(0, swipe.value.roundToInt()) }
            .draggable(
                orientation = Orientation.Vertical,
                state = rememberDraggableState { delta ->
                    val moved = swipe.value + delta
                    scope.launch { swipe.snapTo(if (atTop) moved.coerceAtMost(0f) else moved.coerceAtLeast(0f)) }
                },
                onDragStopped = { velocity ->
                    val towardsEdge = if (atTop) -velocity else velocity
                    if (abs(swipe.value) > swipedAway || (towardsEdge > 800f && swipe.value != 0f)) {
                        onDismiss(toast.id)
                    } else {
                        swipe.animateTo(0f)
                    }
                },
            )
            .semantics { liveRegion = LiveRegionMode.Polite },
        shape = RoundedCornerShape(12.dp),
        color = c.surfaceRaised,
        border = BorderStroke(1.dp, c.borderStrong),
        shadowElevation = 10.dp,
    ) {
        Column(modifier = Modifier.fillMaxWidth()) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 14.dp, end = 6.dp, top = 6.dp, bottom = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Text(
                    text = toast.message,
                    style = MaterialTheme.typography.bodyMedium,
                    color = c.ink,
                    fontWeight = FontWeight.Medium,
                    modifier = Modifier.weight(1f),
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
                if (onUndo != null) {
                    UndoButton(toast) {
                        onDismiss(toast.id)
                        onUndo()
                    }
                }
                IconButton(
                    onClick = { onDismiss(toast.id) },
                    modifier = Modifier.size(36.dp),
                ) {
                    Icon(
                        imageVector = Icons.Outlined.Close,
                        contentDescription = "Dismiss",
                        tint = c.subtle,
                        modifier = Modifier.size(16.dp),
                    )
                }
            }
            if (onUndo != null) UndoCountdown(toast)
        }
    }
}

@Composable
private fun UndoButton(toast: ToastBannerState, onClick: () -> Unit) {
    val c = PiksThemeColors.current
    var secondsLeft by remember { mutableIntStateOf(secondsLeft(toast)) }
    LaunchedEffect(Unit) {
        while (toast.millisLeft() > 0L) {
            secondsLeft = secondsLeft(toast)
            delay(200L)
        }
    }
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(8.dp))
            .background(c.accentSoft)
            .border(1.dp, c.accent.copy(alpha = 0.35f), RoundedCornerShape(8.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 11.dp, vertical = 8.dp),
    ) {
        Text(
            text = "${toast.undoLabel} (${secondsLeft}s)",
            style = MaterialTheme.typography.labelLarge,
            color = c.accentInk,
            fontWeight = FontWeight.Bold,
        )
    }
}

/** The line that runs out with the time left to undo, drawn by the GPU. */
@Composable
private fun UndoCountdown(toast: ToastBannerState) {
    val c = PiksThemeColors.current
    val left = remember {
        Animatable((toast.millisLeft().toFloat() / toast.durationMs.coerceAtLeast(1L)).coerceIn(0f, 1f))
    }
    LaunchedEffect(Unit) {
        left.animateTo(0f, tween(durationMillis = toast.millisLeft().toInt(), easing = LinearEasing))
    }
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(3.dp)
            .background(c.surfaceSubtle),
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .graphicsLayer {
                    transformOrigin = TransformOrigin(0f, 0.5f)
                    scaleX = left.value
                }
                .background(c.accent),
        )
    }
}

private fun ToastBannerState.millisLeft(): Long = (expiresAtMs - System.currentTimeMillis()).coerceAtLeast(0L)

private fun secondsLeft(toast: ToastBannerState): Int = ((toast.millisLeft() + 999L) / 1000L).toInt().coerceAtLeast(1)
