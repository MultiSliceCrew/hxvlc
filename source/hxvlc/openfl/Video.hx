package hxvlc.openfl;

#if (openfl && (cpp || html5))
import haxe.Int64;

import hxvlc.util.VideoQuality;

import lime.app.Event;

import openfl.display.Bitmap;
import openfl.display.BitmapData;

#if cpp
import hxvlc.impl.Instance;
import hxvlc.impl.Media;
import hxvlc.impl.Stats;
import hxvlc.impl.TrackDescription;
import hxvlc.openfl.native.LibVLCVideo;
#else
import hxvlc.openfl.html5.HTML5Video;
#end

/** This class is a video player that uses LibVLC on native and VideoElement on html5 for seamless integration with OpenFL display objects. */
class Video extends Bitmap
{
	/** The media resource locator (MRL). */
	public var mrl(get, never):Null<String>;

	/** Duration of the media in microseconds. */
	public var duration(get, never):Int64;

	/** Statistics related to the media (not supported on html5, always `null`). */
	#if cpp
	public var stats(get, never):Null<Stats>;
	#else
	public var stats(get, never):Null<Dynamic>;
	#end

	/** Indicates whether the media is currently playing. */
	public var isPlaying(get, never):Bool;

	/** Length of the media in milliseconds. */
	public var length(get, never):Int64;

	/** Current time position in the media in milliseconds. */
	public var time(get, set):Int64;

	/** Current playback position as a percentage (0.0 to 1.0). */
	#if cpp
	public var position(get, set):Single;
	#else
	public var position(get, set):Float;
	#end

	/** Playback rate of the video. */
	#if cpp
	public var rate(get, set):Single;
	#else
	public var rate(get, set):Float;
	#end

	/** Volume level (0.0 to 1.0). */
	public var volume(get, set):Float;

	/** Indicates whether seeking is supported. */
	public var isSeekable(get, never):Bool;

	/** Total number of available video tracks (not supported on html5, always `-1`). */
	public var videoTrackCount(get, never):Int;

	/** Selected video track (not supported on html5, always `-1`). */
	public var videoTrack(get, set):Int;

	/** Total number of available audio tracks (not supported on html5, always `-1`). */
	public var audioTrackCount(get, never):Int;

	/** Selected audio track (not supported on html5, always `-1`). */
	public var audioTrack(get, set):Int;

	/** Total number of available subtitle tracks (not supported on html5, always `-1`). */
	public var spuTrackCount(get, never):Int;

	/** Selected subtitle track (not supported on html5, always `-1`). */
	public var spuTrack(get, set):Int;

	/** Whether the media can be paused. */
	public var canPause(get, never):Bool;

	/** How far playback is, from `0` to `1`. */
	public var progress(get, never):Float;

	/** Milliseconds left to play, or `-1` when the length is unknown. */
	public var remaining(get, never):Float;

	/** Index of the current chapter, or `-1` when the media has no chapters (always `-1` on html5). */
	public var chapter(get, set):Int;

	/** Number of chapters in the media, or `-1` when unknown (always `-1` on html5). */
	public var chapterCount(get, never):Int;

	/** Delay of the subtitles in milliseconds. Positive values show them later (always `0` on html5). */
	public var subtitleDelay(get, set):Float;

	/** Delay of the audio in milliseconds. Positive values play it later (always `0` on html5). */
	public var audioDelay(get, set):Float;

	/** Whether subtitles are shown. Turning them on picks the first subtitle track when none is chosen. */
	public var subtitlesEnabled(get, set):Bool;

	/** Bytes used by the video picture in memory, or `0` before the first frame. */
	public var textureBytes(get, never):Float;

	/** Decoder quality and smoothing, applied to the next media that loads. */
	public var quality(default, set):VideoQuality = VideoQuality.defaultQuality;

	/** How much the picture is sharpened, from `0` to `1`. Changing `quality` sets it again. */
	public var sharpness:Float = VideoQuality.defaultQuality.sharpness();

	/** Whether the steps in dark and soft gradients are hidden. Changing `quality` sets it again. */
	public var smoothGradients:Bool = VideoQuality.defaultQuality != VideoQuality.LOW;

	/** Event triggered when the media is opening. */
	public var onOpening(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback starts. */
	public var onPlaying(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback stops. */
	public var onStopped(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback is paused. */
	public var onPaused(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the end of the media is reached. */
	public var onEndReached(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when an error occurs. */
	public var onEncounteredError(default, null):Event<String->Void> = new Event<String->Void>();

	/** Event triggered when the time changes. */
	public var onTimeChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when the position changes. */
	#if cpp
	public var onPositionChanged(default, null):Event<Single->Void> = new Event<Single->Void>();
	#else
	public var onPositionChanged(default, null):Event<Float->Void> = new Event<Float->Void>();
	#end

	/** Event triggered when the length changes. */
	public var onLengthChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when the video format setup is initialized. */
	public var onVideoFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** The hxCodec name of `onVideoFormatSetup`, for code written for hxCodec. */
	public var onTextureSetup(get, never):Event<Void->Void>;

	/** Event triggered when the media format setup is initialized. */
	@:deprecated('onFormatSetup is deprecated, use onVideoFormatSetup instead')
	public var onFormatSetup(get, never):Event<Void->Void>;

	/** Event triggered when a new Elementary Stream (ES) is added. */
	public var onESAdded(default, null):Event<Int->Int->Void> = new Event<Int->Int->Void>();

	/** Event triggered when an Elementary Stream (ES) is deleted. */
	public var onESDeleted(default, null):Event<Int->Int->Void> = new Event<Int->Int->Void>();

	/** Event triggered when an Elementary Stream (ES) is selected. */
	public var onESSelected(default, null):Event<Int->Int->Void> = new Event<Int->Int->Void>();

	/** Event triggered when the media is corked. */
	public var onCorked(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the media is uncorked. */
	public var onUncorked(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the media changes. */
	#if cpp
	public var onMediaChanged(default, null):Event<Media->Void> = new Event<Media->Void>();
	#else
	public var onMediaChanged(default, null):Event<Dynamic->Void> = new Event<Dynamic->Void>();
	#end

	/** Event triggered when the media metadata changes. */
	public var onMediaMetaChanged(default, null):Event<Int->Void> = new Event<Int->Void>();

	/** Event triggered when the media is parsed. */
	public var onMediaParsedChanged(default, null):Event<Int->Void> = new Event<Int->Void>();

	/** Event triggered when a media subitem is added. */
	#if cpp
	public var onMediaSubItemAdded(default, null):Event<Media->Void> = new Event<Media->Void>();
	#else
	public var onMediaSubItemAdded(default, null):Event<Dynamic->Void> = new Event<Dynamic->Void>();
	#end

	/** Event triggered when the media duration changes. */
	public var onMediaDurationChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when a media subitem tree is added. */
	#if cpp
	public var onMediaSubItemTreeAdded(default, null):Event<Media->Void> = new Event<Media->Void>();
	#else
	public var onMediaSubItemTreeAdded(default, null):Event<Dynamic->Void> = new Event<Dynamic->Void>();
	#end

	/** Event triggered when the audio format setup is initialized. */
	public var onAudioFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();

	@:noCompletion
	#if cpp
	private var __backend:LibVLCVideo;
	#else
	private var __backend:HTML5Video;
	#end

	/**
	 * Initializes a Video object.
	 * 
	 * @param instance (Optional) The instance of LibVLC to be used for this Video object (ignored on html5).
	 * @param smoothing Whether or not the object is smoothed when scaled.
	 */
	public function new(?instance:#if cpp Instance #else Dynamic #end, smoothing:Bool = true):Void
	{
		super(new BitmapData(1, 1, true, 0x000000), NEVER, smoothing);

		#if cpp
		__backend = new LibVLCVideo(this, instance);
		#else
		__backend = new HTML5Video(this, instance);
		#end
	}

	/**
	 * Loads a media from the specified location.
	 * 
	 * @param location The location of the media file or stream.
	 * @param options Additional options to configure the media.
	 * @return `true` if the media was loaded successfully, `false` otherwise.
	 */
	public function load(location:Location, ?options:Array<String>):Bool
	{
		return __backend.load(location, options);
	}

	/**
	 * Precaches a media from the specified location.
	 *
	 * Unlike `load()`, this function temporarily starts playback after loading
	 * the media, causing it to be opened and prepared by the media player so it
	 * can begin playback more quickly later.
	 *
	 * The media is automatically paused once initialization is complete.
	 * 
	 * @param location The location of the media file or stream.
	 * @param options Additional options to configure the media.
	 * @return `true` if the media was loaded successfully, `false` otherwise.
	 */
	public function precache(location:Location, ?options:Array<String>):Bool
	{
		return __backend.precache(location, options);
	}

	/**
	 * Starts playback.
	 *
	 * @return `true` if playback started successfully, `false` otherwise.
	 */
	public function play():Bool
	{
		return __backend.play();
	}

	/** Stops playback. */
	public function stop():Void
	{
		__backend.stop();
	}

	/** Pauses playback. */
	public function pause():Void
	{
		__backend.pause();
	}

	/** Resumes playback. */
	public function resume():Void
	{
		__backend.resume();
	}

	/** Toggles the pause state. */
	public function togglePaused():Void
	{
		__backend.togglePaused();
	}

	/** Frees the memory that is used to store the Video object. */
	public function dispose():Void
	{
		__backend.dispose();

		if (bitmapData != null)
		{
			bitmapData.dispose();

			@:nullSafety(Off)
			bitmapData = null;
		}
	}

	/**
	 * Loads a media subitem from the current media's subitems list at the specified index (not supported on html5, always returns `false`).
	 *
	 * @param index The index of the subitem to load.
	 * @param options Additional options to configure the loaded subitem.
	 * @return `true` if the subitem was loaded successfully, `false` otherwise.
	 */
	public function loadFromSubItem(index:Int, ?options:Array<String>):Bool
	{
		return __backend.loadFromSubItem(index, options);
	}

	/**
	 * Parses the current media item with the specified options (not supported on html5, always returns `false`).
	 *
	 * @param parse_flag The parsing option.
	 * @param timeout The timeout in milliseconds.
	 * @return `true` if parsing succeeded, `false` otherwise.
	 */
	public function parseWithOptions(parse_flag:Int, timeout:Int):Bool
	{
		return __backend.parseWithOptions(parse_flag, timeout);
	}

	/** Stops parsing the current media item (not supported on html5, does nothing). */
	public function parseStop():Void
	{
		__backend.parseStop();
	}

	/**
	 * Adds a slave to the current media player (not supported on html5, always returns `false`).
	 *
	 * @param type The slave type.
	 * @param location location of the slave.
	 * @param select `true` if this slave should be selected when it's loaded.
	 * @return `true` on success, `false` otherwise.
	 */
	public function addSlave(type:Int, location:String, select:Bool):Bool
	{
		return __backend.addSlave(type, location, select);
	}

	/**
	 * Gets the description of available audio tracks of the current media player (not supported on html5, always returns an empty array).
	 *
	 * @return The list containing descriptions of available audio tracks.
	 */
	#if cpp
	public function getVideoDescription():Array<TrackDescription>
	#else
	public function getVideoDescription():Array<Dynamic>
	#end
	{
		return __backend.getVideoDescription();
	}

	/**
	 * Gets the description of available audio tracks of the current media player (not supported on html5, always returns an empty array).
	 *
	 * @return The list containing descriptions of available audio tracks.
	 */
	#if cpp
	public function getAudioDescription():Array<TrackDescription>
	#else
	public function getAudioDescription():Array<Dynamic>
	#end
	{
		return __backend.getAudioDescription();
	}

	/**
	 * Gets the description of available available video subtitles of the current media player (not supported on html5, always returns an empty array).
	 * 
	 * @return The list containing descriptions of available available video subtitles.
	 */
	#if cpp
	public function getSpuDescription():Array<TrackDescription>
	#else
	public function getSpuDescription():Array<Dynamic>
	#end
	{
		return __backend.getSpuDescription();
	}

	/**
	 * Retrieves metadata for the current media item (not supported on html5, always returns `null`).
	 * 
	 * @param e_meta The metadata type.
	 * @return The metadata value as a string, or `null` if not available.
	 */
	public function getMeta(e_meta:Int):Null<String>
	{
		return __backend.getMeta(e_meta);
	}

	/**
	 * Sets metadata for the current media item (not supported on html5, does nothing).
	 * 
	 * @param e_meta The metadata type.
	 * @param value The metadata value.
	 */
	public function setMeta(e_meta:Int, value:String):Void
	{
		__backend.setMeta(e_meta, value);
	}

	/**
	 * Saves the metadata of the current media item (not supported on html5, always returns `false`).
	 * 
	 * @return `true` if the metadata was saved successfully, `false` otherwise.
	 */
	public function saveMeta():Bool
	{
		return __backend.saveMeta();
	}


	/** Seeks to `milliseconds`, kept inside the media. Returns false when the media cannot seek. */
	public function seek(milliseconds:Float):Bool
	{
		if (!isSeekable)
			return false;

		final total:Float = haxe.Int64.toInt(length);
		var target:Float = milliseconds < 0 ? 0 : milliseconds;

		if (total > 0 && target > total)
			target = total;

		time = haxe.Int64.fromFloat(target);
		return true;
	}

	/** Seeks forward (or back with a negative value) by `milliseconds`. */
	public function seekBy(milliseconds:Float):Bool
	{
		return seek(haxe.Int64.toInt(time) + milliseconds);
	}

	/** Plays from the start. */
	public function restart():Bool
	{
		if (isSeekable)
		{
			time = 0;

			if (!isPlaying)
				return play();

			return true;
		}

		stop();
		return play();
	}

	/** Adds a subtitle file. */
	public function addSubtitle(location:String, select:Bool = true):Bool
	{
		return addSlave(0, location, select);
	}

	/** Adds an audio file as an extra audio track. */
	public function addAudioTrack(location:String, select:Bool = true):Bool
	{
		return addSlave(1, location, select);
	}

	/** Shows the next frame and stays paused there. */
	public function stepFrame():Void
	{
		if (isPlaying)
			pause();

		#if cpp
		__backend.nextFrame();
		#else
		seekBy(1000 / 30);
		#end
	}

	/** Goes to the next chapter. */
	public function nextChapter():Void
	{
		#if cpp
		__backend.nextChapter();
		#end
	}

	/** Goes to the previous chapter. */
	public function previousChapter():Void
	{
		#if cpp
		__backend.previousChapter();
		#end
	}

	/**
	 * Picks the audio track whose name contains `language`, like `English`, `Português` or `pt`.
	 *
	 * @return Whether a matching track was found.
	 */
	public function selectAudioLanguage(language:String):Bool
	{
		final track:Int = findTrack(getAudioDescription(), language);
		if (track == -2)
			return false;

		audioTrack = track;
		return true;
	}

	/**
	 * Picks the subtitle track whose name contains `language`, like `English`, `Português` or `pt`.
	 *
	 * @return Whether a matching track was found.
	 */
	public function selectSubtitleLanguage(language:String):Bool
	{
		final track:Int = findTrack(getSpuDescription(), language);
		if (track == -2)
			return false;

		spuTrack = track;
		return true;
	}

	/** Names of the audio tracks, in order. */
	public function audioTrackNames():Array<String>
	{
		return trackNames(getAudioDescription());
	}

	/** Names of the subtitle tracks, in order. */
	public function subtitleTrackNames():Array<String>
	{
		return trackNames(getSpuDescription());
	}

	@:noCompletion
	private static function trackNames(tracks:Null<Array<Dynamic>>):Array<String>
	{
		if (tracks == null)
			return [];

		final names:Array<String> = [];
		for (track in tracks)
		{
			final name:Null<String> = track.psz_name;
			names.push(name ?? '');
		}
		return names;
	}

	@:noCompletion
	private static function findTrack(tracks:Null<Array<Dynamic>>, language:String):Int
	{
		if (tracks == null || language == null || language.length == 0)
			return -2;

		final wanted:String = language.toLowerCase();

		for (track in tracks)
		{
			final id:Int = track.i_id;
			final trackName:Null<String> = track.psz_name;
			if (id < 0 || trackName == null)
				continue;

			final name:String = trackName.toLowerCase();
			if (name.indexOf('[$wanted]') >= 0 || name.indexOf(wanted) >= 0)
				return id;
		}

		return -2;
	}

	@:noCompletion
	private function get_onTextureSetup():Event<Void->Void>
	{
		return onVideoFormatSetup;
	}

	@:noCompletion
	private function get_canPause():Bool
	{
		#if cpp
		return __backend.getCanPause();
		#else
		return true;
		#end
	}

	@:noCompletion
	private function get_progress():Float
	{
		final total:Float = haxe.Int64.toInt(length);

		if (total <= 0)
			return 0;

		final current:Float = haxe.Int64.toInt(time) / total;
		return current < 0 ? 0 : (current > 1 ? 1 : current);
	}

	@:noCompletion
	private function get_remaining():Float
	{
		final total:Float = haxe.Int64.toInt(length);

		if (total <= 0)
			return -1;

		final left:Float = total - haxe.Int64.toInt(time);
		return left < 0 ? 0 : left;
	}

	@:noCompletion
	private function get_chapter():Int
	{
		#if cpp
		return __backend.getChapter();
		#else
		return -1;
		#end
	}

	@:noCompletion
	private function set_chapter(value:Int):Int
	{
		#if cpp
		return __backend.setChapter(value);
		#else
		return -1;
		#end
	}

	@:noCompletion
	private function get_chapterCount():Int
	{
		#if cpp
		return __backend.getChapterCount();
		#else
		return -1;
		#end
	}

	@:noCompletion
	private function get_subtitleDelay():Float
	{
		#if cpp
		return __backend.getSubtitleDelay();
		#else
		return 0;
		#end
	}

	@:noCompletion
	private function set_subtitleDelay(value:Float):Float
	{
		#if cpp
		return __backend.setSubtitleDelay(value);
		#else
		return 0;
		#end
	}

	@:noCompletion
	private function get_audioDelay():Float
	{
		#if cpp
		return __backend.getAudioDelay();
		#else
		return 0;
		#end
	}

	@:noCompletion
	private function set_audioDelay(value:Float):Float
	{
		#if cpp
		return __backend.setAudioDelay(value);
		#else
		return 0;
		#end
	}

	@:noCompletion
	private function get_subtitlesEnabled():Bool
	{
		return spuTrack >= 0;
	}

	@:noCompletion
	private function set_subtitlesEnabled(value:Bool):Bool
	{
		if (!value)
		{
			spuTrack = -1;
			return false;
		}

		if (spuTrack >= 0)
			return true;

		final tracks:Null<Array<Dynamic>> = getSpuDescription();
		if (tracks != null)
		{
			for (track in tracks)
			{
				final id:Int = track.i_id;
				if (id >= 0)
				{
					spuTrack = id;
					return true;
				}
			}
		}

		return false;
	}

	@:noCompletion
	private function get_textureBytes():Float
	{
		final data:Null<openfl.display.BitmapData> = bitmapData;
		return data != null ? data.width * data.height * 4.0 : 0;
	}

	@:noCompletion
	private function set_quality(value:VideoQuality):VideoQuality
	{
		quality = value;
		smoothing = value.smoothing();
		sharpness = value.sharpness();
		smoothGradients = value != VideoQuality.LOW;
		return value;
	}

	@:noCompletion
	private function get_mrl():Null<String>
	{
		return __backend.getMrl();
	}

	@:noCompletion
	private function get_duration():Int64
	{
		return __backend.getDuration();
	}

	@:noCompletion
	#if cpp
	private function get_stats():Null<Stats>
	#else
	private function get_stats():Null<Dynamic>
	#end
	{
		return __backend.getStats();
	}

	@:noCompletion
	private function get_isPlaying():Bool
	{
		return __backend.getIsPlaying();
	}

	@:noCompletion
	private function get_length():Int64
	{
		return __backend.getLength();
	}

	@:noCompletion
	private function get_time():Int64
	{
		return __backend.getTime();
	}

	@:noCompletion
	private function set_time(value:Int64):Int64
	{
		return __backend.setTime(value);
	}

	@:noCompletion
	#if cpp
	private function get_position():Single
	#else
	private function get_position():Float
	#end
	{
		return __backend.getPosition();
	}

	@:noCompletion
	#if cpp
	private function set_position(value:Single):Single
	#else
	private function set_position(value:Float):Float
	#end
	{
		return __backend.setPosition(value);
	}

	@:noCompletion
	#if cpp
	private function get_rate():Single
	#else
	private function get_rate():Float
	#end
	{
		return __backend.getRate();
	}

	@:noCompletion
	#if cpp
	private function set_rate(value:Single):Single
	#else
	private function set_rate(value:Float):Float
	#end
	{
		return __backend.setRate(value);
	}

	@:noCompletion
	private function get_volume():Float
	{
		return __backend.getVolume();
	}

	@:noCompletion
	private function set_volume(value:Float):Float
	{
		return __backend.setVolume(value);
	}

	@:noCompletion
	private function get_isSeekable():Bool
	{
		return __backend.getIsSeekable();
	}

	@:noCompletion
	private function get_videoTrackCount():Int
	{
		return __backend.getVideoTrackCount();
	}

	@:noCompletion
	private function get_videoTrack():Int
	{
		return __backend.getVideoTrack();
	}

	@:noCompletion
	private function set_videoTrack(value:Int):Int
	{
		return __backend.setVideoTrack(value);
	}

	@:noCompletion
	private function get_audioTrackCount():Int
	{
		return __backend.getAudioTrackCount();
	}

	@:noCompletion
	private function get_audioTrack():Int
	{
		return __backend.getAudioTrack();
	}

	@:noCompletion
	private function set_audioTrack(value:Int):Int
	{
		return __backend.setAudioTrack(value);
	}

	@:noCompletion
	private function get_spuTrackCount():Int
	{
		return __backend.getSpuTrackCount();
	}

	@:noCompletion
	private function get_spuTrack():Int
	{
		return __backend.getSpuTrack();
	}

	@:noCompletion
	private function set_spuTrack(value:Int):Int
	{
		return __backend.setSpuTrack(value);
	}

	@:noCompletion
	private function get_onFormatSetup():Event<Void->Void>
	{
		return onVideoFormatSetup;
	}

	@:noCompletion
	private override function __enterFrame(event):Void
	{
		__backend.update();
	}

	@:noCompletion
	public function invalidateRender():Void
	{
		__setRenderDirty();
	}

	@:noCompletion
	private override function set_bitmapData(value:BitmapData):BitmapData
	{
		__bitmapData = value;
		__setRenderDirty();
		return __bitmapData;
	}
}
#end
