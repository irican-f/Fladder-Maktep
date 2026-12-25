package nl.jknaapen.fladder.composables.overlays

import GuideChannel
import TVGuideModel
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.core.net.toUri
import androidx.media3.common.C
import androidx.media3.common.util.Util
import coil3.compose.AsyncImage
import nl.jknaapen.fladder.composables.controls.CustomButton
import nl.jknaapen.fladder.objects.VideoPlayerObject

/** Maktep: JellyBot's channels come without programmes (live_tv_native.dart), so there is no timeline to lay out. */
fun TVGuideModel.isChannelList() = channels.isNotEmpty() && channels.all { it.programsLoaded && it.programs.isEmpty() }

/** Live channels are HLS, though few of their addresses say so ("/api/hls?token=..."). ExoPlayer would not find out. */
fun isLiveHls(url: String) = VideoPlayerObject.tvGuide.value?.isChannelList() == true &&
    Util.inferContentType(url.toUri()) == C.CONTENT_TYPE_OTHER &&
    !Regex("\\.(ts|mp4|mkv|flv)$", RegexOption.IGNORE_CASE).containsMatchIn(url.toUri().path.orEmpty())

/** Channel names beside the video. OK opens one, and the list stays until it plays or says why it does not. */
@Composable
fun ChannelListOverlay(
    channels: List<GuideChannel>,
    modifier: Modifier = Modifier,
    overlay: @Composable BoxScope.(showControls: Boolean) -> Unit,
) {
    val isShown by VideoPlayerObject.guideVisible.collectAsState()

    BackHandler(enabled = isShown) {
        VideoPlayerObject.guideVisible.value = false
    }

    Box(modifier = modifier.background(Color.Black)) {
        overlay(!isShown)
        if (isShown) {
            ChannelList(channels = channels, modifier = Modifier.align(Alignment.CenterEnd))
        }
    }
}

@Composable
private fun ChannelList(channels: List<GuideChannel>, modifier: Modifier = Modifier) {
    val playing by VideoPlayerObject.implementation.playbackData.collectAsState()
    val start = remember { channels.indexOfFirst { it.channelId == playing?.currentItem?.id }.coerceAtLeast(0) }
    val listState = rememberLazyListState(initialFirstVisibleItemIndex = (start - 3).coerceAtLeast(0))
    val startFocus = remember { FocusRequester() }
    var opening by remember { mutableStateOf<String?>(null) }
    var message by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(Unit) {
        // The rows exist after the first frame.
        withFrameNanos { }
        runCatching { startFocus.requestFocus() }
    }

    fun open(channel: GuideChannel) {
        opening = channel.channelId
        message = null
        VideoPlayerObject.videoPlayerControls?.loadProgram(channel) { result ->
            // Another one was chosen meanwhile: its own answer counts.
            if (opening == channel.channelId) {
                opening = null
                result
                    .onSuccess { VideoPlayerObject.guideVisible.value = false }
                    .onFailure { message = it.message }
            }
        }
    }

    Column(
        modifier = modifier
            .fillMaxHeight()
            .width(380.dp)
            .background(MaterialTheme.colorScheme.surface.copy(alpha = 0.94f))
            .padding(horizontal = 16.dp),
    ) {
        message?.let {
            Text(
                it,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 20.dp, bottom = 8.dp),
                style = MaterialTheme.typography.bodyLarge,
                color = MaterialTheme.colorScheme.onSurface,
            )
        }
        LazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(vertical = 24.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            items(channels, key = { it.channelId }) { channel ->
                ChannelRow(
                    channel = channel,
                    isPlaying = channel.channelId == playing?.currentItem?.id,
                    isOpening = channel.channelId == opening,
                    onClick = { open(channel) },
                    modifier = if (channel.channelId == channels[start].channelId) {
                        Modifier.focusRequester(startFocus)
                    } else {
                        Modifier
                    },
                )
            }
        }
    }
}

@Composable
private fun ChannelRow(
    channel: GuideChannel,
    isPlaying: Boolean,
    isOpening: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    CustomButton(
        modifier = modifier.fillMaxWidth(),
        onClick = onClick,
        clickAnimation = false,
        shape = RoundedCornerShape(12.dp),
        padding = 0.dp,
        backgroundColor = if (isPlaying) MaterialTheme.colorScheme.primaryContainer else Color.Transparent,
        foreGroundColor = if (isPlaying) {
            MaterialTheme.colorScheme.onPrimaryContainer
        } else {
            MaterialTheme.colorScheme.onSurface
        },
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .height(64.dp)
                .padding(horizontal = 12.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            channel.logoUrl?.let {
                AsyncImage(
                    model = it,
                    contentDescription = null,
                    modifier = Modifier
                        .size(width = 64.dp, height = 44.dp)
                        .clip(RoundedCornerShape(8.dp))
                        // Readable under a white logo as under a black one.
                        .background(LogoPlate)
                        .padding(4.dp),
                )
            }
            Text(
                channel.name,
                modifier = Modifier.weight(1f),
                style = MaterialTheme.typography.titleMedium,
                fontWeight = if (isPlaying) FontWeight.Bold else FontWeight.Medium,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
            if (isOpening) {
                CircularProgressIndicator(
                    modifier = Modifier.size(24.dp),
                    color = LocalContentColor.current,
                    strokeWidth = 3.dp,
                )
            }
        }
    }
}

/** The same grey as liveTvLogoPlate in live_tv_tile.dart. */
private val LogoPlate = Color(0xFF74767E)
