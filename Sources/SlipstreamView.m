#import <QuartzCore/QuartzCore.h>
#import <ScreenSaver/ScreenSaver.h>
#import "SlipstreamRenderer.h"
#import "CinematicSettings.h"

@interface SlipstreamView : ScreenSaverView
@property(atomic, readonly) uint64_t completedFrames;
@property(atomic, readonly) uint64_t presentedFrames;
@end

@implementation SlipstreamView {
    SlipstreamRenderer *_renderer;
    CAMetalLayer *_surface;
    CFTimeInterval _startTime;
    CFTimeInterval _elapsed;
    uint64_t _lastFrameSlot;
    uint64_t _completedFrames;
    uint64_t _presentedFrames;
    BOOL _running;
    NSInteger _frameRate;
    NSWindow *_configurationSheet;
    NSPopUpButton *_frameRatePopup;
}

- (instancetype)initWithFrame:(NSRect)frame isPreview:(BOOL)preview {
    self = [super initWithFrame:frame isPreview:preview];
    if (!self) return nil;
    _frameRate = [SlipstreamCinematicSettings frameRateForBundle:[NSBundle bundleForClass:self.class]];
    // Keep enough callbacks to place 24 frames accurately even on a 60 Hz display.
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

- (BOOL)hasConfigureSheet {
    return YES;
}

- (NSWindow *)configureSheet {
    if (_configurationSheet) return _configurationSheet;
    NSInteger rate = [SlipstreamCinematicSettings frameRateForBundle:[NSBundle bundleForClass:self.class]];
    NSPopUpButton *popup = nil;
    _configurationSheet = [SlipstreamCinematicSettings sheetForCurrentFrameRate:rate
                                                                       target:self
                                                             frameRateControl:&popup
                                                                     okAction:@selector(saveFrameRate:)
                                                                 cancelAction:@selector(cancelFrameRate:)];
    _frameRatePopup = popup;
    return _configurationSheet;
}

- (void)saveFrameRate:(id)sender {
    (void)sender;
    _frameRate = [SlipstreamCinematicSettings frameRateFromPopup:_frameRatePopup];
    [SlipstreamCinematicSettings saveFrameRate:_frameRate forBundle:[NSBundle bundleForClass:self.class]];
    _lastFrameSlot = UINT64_MAX;
    [self finishOptions:NSModalResponseOK];
}

- (void)cancelFrameRate:(id)sender {
    (void)sender;
    [self finishOptions:NSModalResponseCancel];
}

- (void)finishOptions:(NSModalResponse)response {
    NSWindow *sheet = _configurationSheet;
    [sheet.sheetParent endSheet:sheet returnCode:response];
    [sheet orderOut:nil];
    _configurationSheet = nil;
    _frameRatePopup = nil;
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
    _frameRate = [SlipstreamCinematicSettings frameRateForBundle:[NSBundle bundleForClass:self.class]];
    _running = YES;
    _startTime = CACurrentMediaTime();
    _lastFrameSlot = UINT64_MAX;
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
    CFTimeInterval now = CACurrentMediaTime();
    CFTimeInterval sceneTime = _elapsed + (now - _startTime);
    uint64_t slot = UINT64_MAX;
    if (_frameRate == 24) {
        slot = (uint64_t)(sceneTime * 24.0);
        if (slot == _lastFrameSlot) return;
        sceneTime = (CFTimeInterval)slot / 24.0;
    }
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
                                               atSeconds:sceneTime
                                                drawable:drawable];
        [cmd addCompletedHandler:^(id<MTLCommandBuffer> buffer) {
            SlipstreamView *view = weakView;
            if (view && buffer.status == MTLCommandBufferStatusCompleted) {
                @synchronized (view) { view->_completedFrames++; }
            }
        }];
        [cmd commit];
        if (cmd) _lastFrameSlot = slot;
    }
}
@end
