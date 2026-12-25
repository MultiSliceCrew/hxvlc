package hxvlc.util;

enum abstract VideoQuality(Int) from Int to Int
{
	var LOW = 0;
	var BALANCED = 1;
	var HIGH = 2;
	var ULTRA = 3;

	public static var defaultQuality:VideoQuality = #if mobile BALANCED #else HIGH #end;

	/**
	 * Picks a quality for the device: phones and tablets with little memory get `LOW`,
	 * other phones and tablets get `BALANCED`, computers get `HIGH`.
	 *
	 * @param ramMB Memory of the device in megabytes, when known.
	 */
	public static function auto(?ramMB:Int):VideoQuality
	{
		#if mobile
		if (ramMB != null && ramMB > 0 && ramMB < 3000)
			return LOW;
		return BALANCED;
		#else
		if (ramMB != null && ramMB > 0 && ramMB < 4000)
			return BALANCED;
		return HIGH;
		#end
	}

	public static function fromString(value:String):VideoQuality
	{
		return switch (value == null ? '' : value.toLowerCase())
		{
			case 'low': LOW;
			case 'balanced' | 'medium': BALANCED;
			case 'ultra' | 'max': ULTRA;
			default: HIGH;
		}
	}

	public function options():Array<String>
	{
		final result:Array<String> = [':avcodec-threads=0'];

		switch (cast this : VideoQuality)
		{
			case LOW:
				result.push(':avcodec-skiploopfilter=4');
				result.push(':avcodec-fast');
				result.push(':avcodec-hurry-up');
				result.push(':avcodec-hw=any');
			case BALANCED:
				result.push(':avcodec-skiploopfilter=1');
				result.push(':avcodec-hw=any');
			case HIGH:
				result.push(':avcodec-skiploopfilter=0');
				result.push(':avcodec-skip-frame=0');
				result.push(':no-avcodec-fast');
				result.push(':no-avcodec-hurry-up');
				result.push(':avcodec-hw=any');
				result.push(':deinterlace=-1');
				result.push(':deinterlace-mode=yadif');
			case ULTRA:
				result.push(':avcodec-skiploopfilter=0');
				result.push(':avcodec-skip-frame=0');
				result.push(':avcodec-skip-idct=0');
				result.push(':no-avcodec-fast');
				result.push(':no-avcodec-hurry-up');
				result.push(':avcodec-hw=none');
				result.push(':deinterlace=-1');
				result.push(':deinterlace-mode=yadif2x');
		}

		return result;
	}

	public function smoothing():Bool
	{
		return this != LOW;
	}

	/** How much the picture is sharpened after decoding, from `0` to `1`. */
	public function sharpness():Float
	{
		return switch (cast this : VideoQuality)
		{
			case HIGH: 0.2;
			case ULTRA: 0.35;
			default: 0;
		}
	}

	public function toString():String
	{
		return switch (cast this : VideoQuality)
		{
			case LOW: 'low';
			case BALANCED: 'balanced';
			case HIGH: 'high';
			case ULTRA: 'ultra';
		}
	}
}
