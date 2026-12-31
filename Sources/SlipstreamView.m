#import <QuartzCore/QuartzCore.h>
#import <ScreenSaver/ScreenSaver.h>
#import "SlipstreamRenderer.h"

@interface SlipstreamView : ScreenSaverView
@property(atomic, readonly) uint64_t completedFrames;
@property(atomic, readonly) uint64_t presentedFrames;
@end

@implementation SlipstreamView {
    SlipstreamRenderer *_renderer;
    CAMetalLayer *_surface;
    CFTimeInterval _startTime;
    CFTimeInterval _elapsed;
    uint64_t _completedFrames;
    uint64_t _presentedFrames;
    BOOL _running;
}

- (instancetype)initWithFrame:(NSRect)frame isPreview:(BOOL)preview {
    self = [super initWithFrame:frame isPreview:preview];
    if (!self) return nil;
    self.animationTimeInterval = 1. / (preview ? 30. : 60.);
    NSError *error = nil;
    NSURL *resources = [NSBundle bundleForClass:self.class].resourceURL;
    _renderer = [[SlipstreamRenderer alloc] initWithResources:resources error:&error];
    if (!_renderer) {
        NSLog(@"Slipstream could not start: %@", error.localizedDescription);
        return nil;
    }
    self.wantsLayer = YES;
    self.layer.backgroundColor = NSColor.blackColor.CGColor;
    _surface = [CAMetalLayer layer];
    _surface.device = _renderer.device;
    _surface.pixelFormat = MTLPixelFormatBGRA8Unorm;
    _surface.framebufferOnly = YES;
    _surface.opaque = YES;
    _surface.colorspace = NSColorSpace.sRGBColorSpace.CGColorSpace;
    [self.layer addSublayer:_surface];
    [self resizeSurface];
    return self;
}

- (void)resizeSurface {
    if (!_surface) return;
    CGFloat scale = self.window.backingScaleFactor ?: 1.;
    CGSize size = self.bounds.size;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _surface.frame = self.layer.bounds;
    _surface.contentsScale = scale;
    _surface.drawableSize = CGSizeMake(MAX(1, round(size.width*scale)), MAX(1, round(size.height*scale)));
    [CATransaction commit];
}

- (void)layout {
    [super layout];
    [self resizeSurface];
}

- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    [self resizeSurface];
}

- (void)viewDidChangeBackingProperties {
    [super viewDidChangeBackingProperties];
    [self resizeSurface];
}

- (void)startAnimation {
    if (_running) return;
    _running = YES;
    _startTime = CACurrentMediaTime();
    [super startAnimation];
    [self animateOneFrame];
}

- (void)stopAnimation {
    if (!_running) return;
    _elapsed += CACurrentMediaTime() - _startTime;
    _running = NO;
    [super stopAnimation];
}

- (uint64_t)completedFrames {
    @synchronized (self) { return _completedFrames; }
}

- (uint64_t)presentedFrames {
    @synchronized (self) { return _presentedFrames; }
}

- (void)animateOneFrame {
    if (!_running || !self.window || NSIsEmptyRect(self.bounds)) return;
    @autoreleasepool {
        id<CAMetalDrawable> drawable = [_surface nextDrawable];
        if (!drawable) return;
        __weak SlipstreamView *weakView = self;
        [drawable addPresentedHandler:^(id<MTLDrawable> frame) {
            SlipstreamView *view = weakView;
            if (view && frame.presentedTime > 0) {
                @synchronized (view) { view->_presentedFrames++; }
            }
        }];
        id<MTLCommandBuffer> cmd = [_renderer encodeInto:drawable.texture
                                               atSeconds:_elapsed+(CACurrentMediaTime() - _startTime)
                                                drawable:drawable];
        [cmd addCompletedHandler:^(id<MTLCommandBuffer> buffer) {
            SlipstreamView *view = weakView;
            if (view && buffer.status == MTLCommandBufferStatusCompleted) {
                @synchronized (view) { view->_completedFrames++; }
            }
        }];
        [cmd commit];
    }
}
@end
