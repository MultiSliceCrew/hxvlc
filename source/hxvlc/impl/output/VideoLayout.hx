package hxvlc.impl.output;

#if cpp
/** Where the pixels of a frame are in memory. */
class VideoLayout
{
	private static inline final ALIGNMENT:Int = 64;

	/** Four letter code of the pixels, `RV32` when they are already RGB. */
	public final chroma:String;

	/** Whether brightness and colors are in separate planes. */
	public final planar:Bool;

	/** Whether the brightness uses all the values from 0 to 255, like in JPEG pictures. */
	public final fullRange:Bool;

	public final width:Int;
	public final height:Int;

	/** Bytes from one row to the next. */
	public var pitch(default, null):Int = 0;

	public var lines(default, null):Int = 0;
	public var colorWidth(default, null):Int = 0;
	public var colorHeight(default, null):Int = 0;
	public var colorPitch(default, null):Int = 0;
	public var colorLines(default, null):Int = 0;
	public var halfColumns(default, null):Bool = false;
	public var blueOffset(default, null):Int = 0;
	public var redOffset(default, null):Int = 0;

	/** Bytes of a whole frame. */
	public var size(default, null):Int = 0;

	/** HD videos use other numbers to turn their colors into RGB. */
	public var highDefinition(get, never):Bool;

	public function new(chroma:String, width:Int, height:Int):Void
	{
		this.chroma = chroma;
		this.width = width;
		this.height = height;

		planar = chroma.charAt(1) == '4';
		fullRange = chroma.charAt(0) == 'J';

		if (!planar)
		{
			pitch = width * 4;
			lines = height;
			size = pitch * lines;

			return;
		}

		halfColumns = chroma != 'I444' && chroma != 'J444';
		final halfRows:Bool = chroma == 'I420' || chroma == 'J420';

		pitch = align(width, ALIGNMENT);
		lines = align(height, 32);
		colorWidth = halfColumns ? (width + 1) >> 1 : width;
		colorHeight = halfRows ? (height + 1) >> 1 : height;
		colorPitch = halfColumns ? pitch >> 1 : pitch;
		colorLines = halfRows ? lines >> 1 : lines;
		blueOffset = pitch * lines;
		redOffset = blueOffset + colorPitch * colorLines;
		size = redOffset + colorPitch * colorLines;
	}

	/**
	 * Picks the layout to ask LibVLC for.
	 *
	 * @param source Four letter code of the decoded frames.
	 * @param planar Whether separate planes can be used.
	 */
	public static function pick(source:String, planar:Bool):String
	{
		if (!planar)
			return 'RV32';

		return switch (source)
		{
			case 'I420' | 'J420' | 'I422' | 'J422' | 'I444' | 'J444': source;
			case 'YV12' | 'NV12' | 'NV21' | 'I0AL' | 'I0AB' | 'P010' | 'I09L' | 'I0CL' | 'I0CB' | 'CVPN' | 'CVPI' | 'DX11' | 'DXA9' | 'VAOP' | 'VDV0': 'I420';
			case 'I2AL' | 'I2AB' | 'I29L' | 'I2CL' | 'UYVY' | 'YUY2' | 'YUYV': 'I422';
			case 'I4AL' | 'I4AB' | 'I49L' | 'I4CL': 'I444';
			default: 'RV32';
		}
	}

	private static inline function align(value:Int, to:Int):Int
	{
		return Std.int((value + to - 1) / to) * to;
	}

	private inline function get_highDefinition():Bool
	{
		return height >= 720 || width >= 1280;
	}
}
#end
