package hxvlc.openfl.native;

#if (openfl && cpp && (lime_opengl || lime_opengles))
import haxe.io.Bytes;
import haxe.io.BytesData;

import hxvlc.impl.output.VideoLayout;

import lime.utils.ArrayBufferView;
import lime.utils.UInt8Array;

import openfl.Vector;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DBlendFactor;
import openfl.display3D.Context3DCompareMode;
import openfl.display3D.Context3DTriangleFace;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.Program3D;
import openfl.display3D.VertexBuffer3D;
import openfl.display3D._internal.GLUniformLocation;
import openfl.display3D.textures.TextureBase;

/**
 * Turns the brightness and color planes of a decoded frame into an RGB texture on the GPU.
 *
 * Compared to asking LibVLC for RGB pixels, the color of HD videos is right (LibVLC always uses the table for SD
 * videos), color edges are smooth instead of blocky, and less than half of the bytes go to the GPU.
 */
@:access(openfl.display3D.Context3D)
@:access(openfl.display3D.Program3D)
@:access(openfl.display3D._internal.Context3DState)
@:nullSafety(Off)
class PlanarConverter
{
	static final VERTEX:String = '
		attribute vec2 aPosition;
		varying vec2 vCoord;

		void main(void)
		{
			vCoord = aPosition * 0.5 + 0.5;
			gl_Position = vec4(aPosition, 0.0, 1.0);
		}
	';

	static final FRAGMENT:String = '
		#ifdef GL_ES
		#ifdef GL_FRAGMENT_PRECISION_HIGH
		precision highp float;
		#else
		precision mediump float;
		#endif
		#endif

		varying vec2 vCoord;

		uniform sampler2D uLuma;
		uniform sampler2D uBlue;
		uniform sampler2D uRed;
		uniform vec4 uArea;
		uniform vec4 uTexel;
		uniform vec3 uRange;
		uniform vec4 uMatrix;
		uniform vec2 uDetail;

		float luma(vec2 at)
		{
			return texture2D(uLuma, clamp(at, uTexel.xy * 0.5, uArea.xy - uTexel.xy * 0.5)).r;
		}

		void main(void)
		{
			vec2 at = vCoord * uArea.xy;
			float y = luma(at);

			if (uDetail.x > 0.0)
			{
				float up = luma(at - vec2(0.0, uTexel.y));
				float down = luma(at + vec2(0.0, uTexel.y));
				float left = luma(at - vec2(uTexel.x, 0.0));
				float right = luma(at + vec2(uTexel.x, 0.0));
				float low = min(y, min(min(up, down), min(left, right)));
				float high = max(y, max(max(up, down), max(left, right)));
				float amount = sqrt(clamp(min(low, 1.0 - high) / max(high, 0.001), 0.0, 1.0)) * -0.2 * uDetail.x;
				y = clamp(((up + down + left + right) * amount + y) / (1.0 + 4.0 * amount), low, high);
			}

			vec2 colorAt = clamp(vCoord * uArea.zw + vec2(uTexel.z * uRange.z, 0.0), uTexel.zw * 0.5, uArea.zw - uTexel.zw * 0.5);
			float blue = texture2D(uBlue, colorAt).r - 0.50196;
			float red = texture2D(uRed, colorAt).r - 0.50196;

			y = (y - uRange.x) * uRange.y;
			vec3 color = vec3(y + uMatrix.x * red, y - uMatrix.y * blue - uMatrix.z * red, y + uMatrix.w * blue);

			if (uDetail.y > 0.0)
			{
				float noise = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
				color += (noise - 0.5) * uDetail.y / 255.0;
			}

			gl_FragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
		}
	';

	/** How much the brightness is sharpened, from `0` to `1`. */
	public var sharpness:Float = 0;

	/** Whether a very light noise hides the steps in dark and soft gradients. */
	public var smoothGradients:Bool = true;

	public final layout:VideoLayout;

	private final context:Context3D;
	private final luma:PlaneTexture;
	private final blue:PlaneTexture;
	private final red:PlaneTexture;
	private final program:Program3D;
	private final vertices:VertexBuffer3D;
	private final indices:IndexBuffer3D;
	private var uniforms:Null<Map<String, GLUniformLocation>> = null;

	/** Whether this device can convert the frames. */
	public static function isSupported(context:Null<Context3D>):Bool
	{
		if (context == null || context.gl == null)
			return false;

		return context.gl.getParameter(context.gl.MAX_TEXTURE_IMAGE_UNITS) >= 3;
	}

	public function new(context:Context3D, layout:VideoLayout):Void
	{
		this.context = context;
		this.layout = layout;

		luma = new PlaneTexture(context, layout.pitch, layout.height);
		blue = new PlaneTexture(context, layout.colorPitch, layout.colorHeight);
		red = new PlaneTexture(context, layout.colorPitch, layout.colorHeight);

		program = context.createProgram(GLSL);
		program.uploadSources(VERTEX, FRAGMENT);

		vertices = context.createVertexBuffer(4, 2);
		vertices.uploadFromVector(Vector.ofArray([-1.0, -1.0, 1.0, -1.0, -1.0, 1.0, 1.0, 1.0]), 0, 4);

		indices = context.createIndexBuffer(6);
		indices.uploadFromVector(Vector.ofArray(([0, 1, 2, 2, 1, 3] : Array<UInt>)), 0, 6);
	}

	/** Sends the planes of a frame to the GPU. The pixels are not needed afterwards. */
	public function upload(pixels:BytesData):Void
	{
		if (pixels.length < layout.size)
			return;

		final bytes:Bytes = Bytes.ofData(pixels);
		luma.upload(UInt8Array.fromBytes(bytes, 0, layout.pitch * layout.height));
		blue.upload(UInt8Array.fromBytes(bytes, layout.blueOffset, layout.colorPitch * layout.colorHeight));
		red.upload(UInt8Array.fromBytes(bytes, layout.redOffset, layout.colorPitch * layout.colorHeight));
	}

	/** Draws the last uploaded frame into `target`. */
	public function draw(target:TextureBase):Void
	{
		final state = context.__state;
		final savedTarget:TextureBase = state.renderToTexture;
		final savedTargetDepth:Bool = state.renderToTextureDepthStencil;
		final savedTargetAntiAlias:Int = state.renderToTextureAntiAlias;
		final savedTargetSurface:Int = state.renderToTextureSurfaceSelector;
		final savedProgram:Program3D = state.program;
		final savedSourceRGB:Context3DBlendFactor = state.blendSourceRGBFactor;
		final savedSourceAlpha:Context3DBlendFactor = state.blendSourceAlphaFactor;
		final savedDestinationRGB:Context3DBlendFactor = state.blendDestinationRGBFactor;
		final savedDestinationAlpha:Context3DBlendFactor = state.blendDestinationAlphaFactor;
		final savedCulling:Context3DTriangleFace = state.culling;
		final savedDepthMask:Bool = state.depthMask;
		final savedCompare:Context3DCompareMode = state.depthCompareMode;
		final savedScissor:Bool = state.scissorEnabled;
		final savedRed:Bool = state.colorMaskRed;
		final savedGreen:Bool = state.colorMaskGreen;
		final savedBlue:Bool = state.colorMaskBlue;
		final savedAlpha:Bool = state.colorMaskAlpha;

		context.setRenderToTexture(target);
		context.setProgram(program);
		context.setBlendFactors(ONE, ZERO);
		context.setCulling(NONE);
		context.setDepthTest(false, ALWAYS);
		context.setColorMask(true, true, true, true);
		state.scissorEnabled = false;

		for (index => plane in [luma, blue, red])
		{
			context.setTextureAt(index, plane);
			context.setSamplerStateAt(index, CLAMP, LINEAR, MIPNONE);
		}

		context.__flushGLProgram();
		setUniforms();

		final position:Int = program.getAttributeIndex('aPosition');
		context.setVertexBufferAt(position, vertices, 0, FLOAT_2);
		context.drawTriangles(indices, 0, 2);
		context.setVertexBufferAt(position, null);

		for (index in 0...3)
			context.setTextureAt(index, null);

		state.blendSourceRGBFactor = savedSourceRGB;
		state.blendSourceAlphaFactor = savedSourceAlpha;
		state.blendDestinationRGBFactor = savedDestinationRGB;
		state.blendDestinationAlphaFactor = savedDestinationAlpha;
		state.scissorEnabled = savedScissor;
		context.setCulling(savedCulling);
		context.setDepthTest(savedDepthMask, savedCompare);
		context.setColorMask(savedRed, savedGreen, savedBlue, savedAlpha);
		context.setProgram(savedProgram);

		if (savedTarget != null)
			context.setRenderToTexture(savedTarget, savedTargetDepth, savedTargetAntiAlias, savedTargetSurface);
		else
			context.setRenderToBackBuffer();
	}

	public function dispose():Void
	{
		luma.dispose();
		blue.dispose();
		red.dispose();
		vertices.dispose();
		indices.dispose();
		program.dispose();
	}

	private function setUniforms():Void
	{
		final gl = context.gl;

		if (uniforms == null)
		{
			uniforms = [];
			for (name in ['uLuma', 'uBlue', 'uRed', 'uArea', 'uTexel', 'uRange', 'uMatrix', 'uDetail'])
				uniforms.set(name, gl.getUniformLocation(@:privateAccess program.__shaderProgram, name));
		}

		gl.uniform1i(uniforms.get('uLuma'), 0);
		gl.uniform1i(uniforms.get('uBlue'), 1);
		gl.uniform1i(uniforms.get('uRed'), 2);
		gl.uniform4f(uniforms.get('uArea'), layout.width / layout.pitch, 1, layout.colorWidth / layout.colorPitch, 1);
		gl.uniform4f(uniforms.get('uTexel'), 1 / layout.pitch, 1 / layout.height, 1 / layout.colorPitch, 1 / layout.colorHeight);

		// Colors of videos with half the columns are placed on the left pixel of each pair, except in JPEG frames.
		final shift:Float = layout.halfColumns && !layout.fullRange ? 0.25 : 0;
		final scale:Float = layout.fullRange ? 1 : 255 / 224;

		if (layout.fullRange)
			gl.uniform3f(uniforms.get('uRange'), 0, 1, shift);
		else
			gl.uniform3f(uniforms.get('uRange'), 16 / 255, 255 / 219, shift);

		if (layout.highDefinition)
			gl.uniform4f(uniforms.get('uMatrix'), 1.5748 * scale, 0.187324 * scale, 0.468124 * scale, 1.8556 * scale);
		else
			gl.uniform4f(uniforms.get('uMatrix'), 1.402 * scale, 0.344136 * scale, 0.714136 * scale, 1.772 * scale);

		gl.uniform2f(uniforms.get('uDetail'), sharpness, smoothGradients ? 1 : 0);
	}
}

/** One plane of a frame, with a single channel. */
@:access(openfl.display3D.Context3D)
@:nullSafety(Off)
private class PlaneTexture extends TextureBase
{
	public function new(context:Context3D, width:Int, height:Int):Void
	{
		super(context);

		final gl = __context.gl;
		final modern:Bool = supportsRed(context);

		__width = width;
		__height = height;
		__textureTarget = gl.TEXTURE_2D;
		__internalFormat = modern ? gl.R8 : gl.LUMINANCE;
		__format = modern ? gl.RED : gl.LUMINANCE;

		__context.__bindGLTexture2D(__textureID);
		gl.texImage2D(__textureTarget, 0, __internalFormat, width, height, 0, __format, gl.UNSIGNED_BYTE, (null : ArrayBufferView));
		__context.__bindGLTexture2D(null);
	}

	public function upload(data:UInt8Array):Void
	{
		final gl = __context.gl;

		__context.__bindGLTexture2D(__textureID);
		gl.texSubImage2D(__textureTarget, 0, 0, 0, __width, __height, __format, gl.UNSIGNED_BYTE, data);
		__context.__bindGLTexture2D(null);
	}

	private static function supportsRed(context:Context3D):Bool
	{
		final renderer = context.__context;

		if (renderer == null)
			return false;

		final major:Null<Int> = Std.parseInt(renderer.version ?? "");

		return major != null && major >= 3;
	}
}
#end
