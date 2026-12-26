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
using Avalonia;
using ImageGlass.Common.Extensions;
using ImageGlass.Common.Loggers;
using System;

namespace ImageGlass.UI.Viewer;

public partial class ViewerControl
{
    // Keep the source pixel under the center, even if the viewport changes during decoding.
    private readonly record struct ViewAnchor(Size Pixels, double Zoom, Point Center);
    private ViewAnchor? _pendingView;

    private ViewAnchor? CaptureView()
    {
        // A second arrow press can cancel a decode before it produces any usable geometry.
        if (_pendingView is not null) return _pendingView;
        if (BitmapSize.IsEmpty || DrawingArea.IsEmpty || DestRect.IsEmpty || SrcRect.IsEmpty
            || _isPreviewing || ZoomMode == ZoomMode.LockZoom) return null;
        if (!_zooming.IsManual && _logicalSrcPoint == default) return null;

        var center = new Point(
            SrcRect.X + (DrawingArea.Center.X - DestRect.X) * SrcRect.Width / DestRect.Width,
            SrcRect.Y + (DrawingArea.Center.Y - DestRect.Y) * SrcRect.Height / DestRect.Height);
        return new ViewAnchor(BitmapSize, _zooming.Factor, center);
    }

    private bool TryRestoreView()
    {
        var view = _pendingView;
        _pendingView = null;
        if (view is not { } saved || saved.Pixels != BitmapSize || DrawingArea.IsEmpty
            || ZoomMode == ZoomMode.LockZoom) return false;

        // For a fitting axis the panning code expects an offset relative to a centered image.
        // For an overflowing axis it expects the left/top of the visible source rectangle.
        var ratio = Dpi / saved.Zoom;
        _logicalSrcPoint = new Point(
            saved.Center.X - Math.Min(BitmapSize.Width, DrawingArea.Width * ratio) / 2,
            saved.Center.Y - Math.Min(BitmapSize.Height, DrawingArea.Height * ratio) / 2);
        _zooming.ZoomedPoint = default;
        _zooming.OldFactor = saved.Zoom;
        _isPreviewing.SetFalse();
        SetZoomFactor(saved.Zoom, true);
        if (PhotoTrace.Enabled) PhotoTrace.Mark("viewer:restored-view", Photo?.FilePath,
            $"zoom={ZoomFactor} center={saved.Center} source={SrcRect}");
        return true;
    }
}
