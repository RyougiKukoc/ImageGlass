/*
ImageGlass - A Fast, Seamless Photo Viewer
Copyright (C) 2010 - 2027 DUONG DIEU PHAP
Project homepage: https://imageglass.org

This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with this program.  If not, see <https://www.gnu.org/licenses/>.
*/
using ImageGlass.Common;
using ImageGlass.Common.Loggers;
using ImageGlass.Common.Photoing;
using SkiaSharp;
using System;

namespace ImageGlass.UI.Viewer;

/// <summary>Quantize the sampled display color in device pixels, without writing to the source.</summary>
internal static class DisplayDithering
{
    // Thresholds are fixed in device coordinates. Moving the image does not animate the noise,
    // and tiles and the low-resolution proxy use the same sequence at a given screen pixel.
    private const string Source = """
        uniform shader photo;
        uniform float4 transform;
        uniform float levels;
        uniform float algorithm;

        float rank2(float2 p) {
            float2 b = mod(floor(p), 2.0);
            return 2.0 * mod(b.x + b.y, 2.0) + b.y;
        }

        float threshold(float2 p) {
            if (algorithm < 1.5) {
                float rank = 16.0 * rank2(p) + 4.0 * rank2(p * 0.5) + rank2(p * 0.25);
                return (rank + 0.5) / 64.0;
            }
            if (algorithm < 2.5) {
                return fract(52.9829189 * fract(dot(p, float2(0.06711056, 0.00583715))));
            }
            float3 h = fract(p.xyx * 0.1031);
            h += dot(h, h.yzx + 33.33);
            return fract((h.x + h.y) * h.z);
        }

        half4 main(float2 xy) {
            float4 c = photo.eval(xy);
            float2 pixel = floor(xy * transform.xy + transform.zw);
            float noise = threshold(pixel);
            float3 q = floor(clamp(c.rgb, 0.0, c.a) * levels + noise) / levels;
            return half4(min(q, float3(c.a)), c.a);
        }
        """;

    private static readonly Lazy<SKRuntimeEffect?> Effect = new(() =>
    {
        var effect = SKRuntimeEffect.CreateShader(Source, out var error);
        if (effect is null) PhotoTrace.Mark("dither:compile-error", null, error);
        return effect;
    });

    // Avalonia's Win32 compositing surface can be 8-bit even with a 10-bit monitor.
    // Query the draw surface, not the OS monitor setting. Do not read back a GPU frame.
    internal static int OutputBits(SKCanvas canvas)
    {
        var surface = canvas.Surface;
        if (surface is null) return 8; // picture recording / Win32 SDR fallback
        using var pixmap = surface.PeekPixels();
        if (pixmap is not null) return SkiaCodec.GetBitsPerChannel(pixmap.ColorType);
        using var sample = surface.Snapshot(new SKRectI(0, 0, 1, 1));
        return sample is null ? 8 : SkiaCodec.GetBitsPerChannel(sample.ColorType);
    }

    internal static bool TryDraw(SKCanvas canvas, SKImage image, SKRect src, SKRect dest,
        SKSamplingOptions sampling, DisplayDitherMode mode, int sourceBits, int outputBits)
    {
        if (mode is not (DisplayDitherMode.Bayer8x8 or DisplayDitherMode.InterleavedGradient or DisplayDitherMode.WhiteNoise)
            || outputBits is not (8 or 10) || sourceBits <= outputBits
            || SkiaCodec.GetBitsPerChannel(image.ColorType) <= outputBits
            || src.Width <= 0 || src.Height <= 0 || dest.Width <= 0 || dest.Height <= 0
            || Effect.Value is not { } effect) return false;

        float sx = dest.Width / src.Width, sy = dest.Height / src.Height;
        var matrix = SKMatrix.CreateScaleTranslation(sx, sy, dest.Left - src.Left * sx, dest.Top - src.Top * sy);
        using var imageShader = image.ToShader(SKShaderTileMode.Clamp, SKShaderTileMode.Clamp, sampling, matrix);
        if (imageShader is null) return false;
        var t = canvas.TotalMatrix;
        using var uniforms = new SKRuntimeEffectUniforms(effect);
        uniforms["transform"] = new[] { t.ScaleX, t.ScaleY, t.TransX, t.TransY };
        uniforms["levels"] = (float)((1 << outputBits) - 1);
        uniforms["algorithm"] = (float)mode;
        using var children = new SKRuntimeEffectChildren(effect);
        children["photo"] = imageShader;
        using var shader = effect.ToShader(uniforms, children);
        if (shader is null) return false;
        using var paint = new SKPaint { Shader = shader, IsDither = false };
        canvas.DrawRect(dest, paint);
        return true;
    }
}
