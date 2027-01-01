#import <AppKit/AppKit.h>
#import <ScreenSaver/ScreenSaver.h>
#import <QuartzCore/QuartzCore.h>
#import <Metal/Metal.h>

static void check(BOOL ok, NSString *description) {
    fprintf(stdout,"%s %s\n", ok ? "PASS" : "FAIL", description.UTF8String);
    if (!ok) exit(1);
}

static void pump(double seconds) {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while (deadline.timeIntervalSinceNow > 0.) @autoreleasepool {
        NSEvent *event = [NSApp nextEventMatchingMask:NSEventMaskAny
                                            untilDate:[NSDate dateWithTimeIntervalSinceNow:.01]
                                               inMode:NSDefaultRunLoopMode dequeue:YES];
        if (event) [NSApp sendEvent:event];
        [NSApp updateWindows];
        [CATransaction flush];
    }
}

static CAMetalLayer *surface(ScreenSaverView *view) {
    for (CALayer *layer in view.layer.sublayers)
        if ([layer isKindOfClass:CAMetalLayer.class]) return (CAMetalLayer *)layer;
    return nil;
}

static NSUInteger frames(ScreenSaverView *view, NSString *key) {
    return [[view valueForKey:key] unsignedIntegerValue];
}

// Stop prevents new submissions. Work submitted before stop may still be
// running. Queue an empty command buffer behind it before reading the count.
static BOOL drainQueue(ScreenSaverView *view) {
    id<MTLCommandQueue> queue = [view valueForKeyPath:@"renderer.queue"];
    id<MTLCommandBuffer> marker = [queue commandBuffer];
    if (!marker) return NO;
    [marker commit];
    [marker waitUntilCompleted];
    return marker.status == MTLCommandBufferStatusCompleted;
}

static void exercise(Class cls, BOOL preview, BOOL visible) {
    NSRect rect = NSMakeRect(0.,0., preview ? 320. : 1600., preview ? 200. : 900.);
    NSWindow *window = [[NSWindow alloc] initWithContentRect:rect styleMask:NSWindowStyleMaskBorderless
                                                     backing:NSBackingStoreBuffered defer:NO];
    window.ignoresMouseEvents = YES;
    ScreenSaverView *view = [[cls alloc] initWithFrame:rect isPreview:preview];
    window.contentView = view;
    [window displayIfNeeded];
    check(view && view.window && view.isPreview == preview && surface(view),
          preview ? @"created native preview" : @"created native full-size view");
    NSSize target = preview ? NSMakeSize(400.,250.) : NSMakeSize(1920.,1080.);
    [window setContentSize:target];
    [view layoutSubtreeIfNeeded];
    [window displayIfNeeded];
    CGSize size = surface(view).drawableSize;
    CGFloat scale = window.backingScaleFactor;
    check(NSEqualSizes(view.bounds.size,target) && size.width == round(target.width*scale) &&
          size.height == round(target.height*scale), @"resize tracks backing dimensions");

    // Only the explicit display test orders windows in. No screen capture.
    if (visible) {
        if (!preview) [window setContentSize:NSMakeSize(640.,360.)];
        [window center];
        [window orderFrontRegardless];
        pump(.2);
    }
    [view startAnimation];
    pump(.8);
    NSUInteger n = frames(view, @"completedFrames");
    check(n>2, [NSString stringWithFormat:@"GPU completed %lu frames", (unsigned long)n]);
    if (visible) check(frames(view, @"presentedFrames")>2, @"window server presented frames");
    [view stopAnimation];
    BOOL stopped = !view.isAnimating && drainQueue(view);
    NSUInteger paused = frames(view, @"completedFrames");
    // Simulate a late tick as well as the normal event loop while paused.
    [view animateOneFrame];
    pump(.22);
    check(stopped && !view.isAnimating && drainQueue(view) &&
          frames(view, @"completedFrames")==paused, @"paused with a stable frame count");
    [view startAnimation];
    pump(.35);
    check(view.isAnimating && frames(view, @"completedFrames")>paused+1, @"resumed GPU rendering");
    [view stopAnimation];
    [window orderOut:nil];
}

// Only run save and restore tests on a temporary bundle with a test-only ID.
static void exerciseOptions(NSBundle *bundle) {
    check([bundle.bundleIdentifier hasSuffix:@".cadence-test"], @"isolated preferences");
    ScreenSaverDefaults *defaults = [ScreenSaverDefaults defaultsForModuleWithName:bundle.bundleIdentifier];
    [defaults removeObjectForKey:@"FrameRate"];
    [defaults synchronize];
    NSRect rect = NSMakeRect(0, 0, 640, 360);
    NSWindow *host = [[NSWindow alloc] initWithContentRect:rect styleMask:NSWindowStyleMaskBorderless
                                                   backing:NSBackingStoreBuffered defer:NO];
    for (int pass = 0; pass < 3; pass++) {
        ScreenSaverView *view = [[bundle.principalClass alloc] initWithFrame:rect isPreview:NO];
        host.contentView = view;
        check(view.hasConfigureSheet, @"settings available");
        NSWindow *sheet = view.configureSheet;
        NSPopUpButton *rate = nil;
        NSButton *save = nil, *cancel = nil;
        for (NSView *item in sheet.contentView.subviews) {
            if ([item isKindOfClass:NSPopUpButton.class]) rate = (NSPopUpButton *)item;
            else if ([item isKindOfClass:NSButton.class]) {
                NSButton *button = (NSButton *)item;
                if ([button.title isEqualToString:@"Save"]) save = button;
                if ([button.title isEqualToString:@"Cancel"]) cancel = button;
            }
        }
        check(rate && save && cancel && rate.numberOfItems == 2, @"two rates and save/cancel actions");
        check(rate.indexOfSelectedItem == (pass == 2 ? 1 : 0), @"restored frame rate");
        [rate selectItemAtIndex:1];
        if (pass == 1) {
            [save performClick:nil];
            check([defaults integerForKey:@"FrameRate"] == 24, @"saved cinematic mode");
        } else {
            [rate selectItemAtIndex:pass == 2 ? 0 : 1];
            [cancel performClick:nil];
            check([defaults integerForKey:@"FrameRate"] == (pass == 2 ? 24 : 0), @"cancel leaves choice unchanged");
        }
        if (pass == 1) continue;
        [host displayIfNeeded];
        [view startAnimation];
        pump(.2);
        NSUInteger before = frames(view, @"completedFrames");
        double start = CACurrentMediaTime();
        pump(1.5);
        double fps = (frames(view, @"completedFrames") - before) / (CACurrentMediaTime() - start);
        [view stopAnimation];
        printf("MEASURE %s %.2f fps\n", pass == 2 ? "Cinematic" : "Smooth", fps);
        check(fps > 0 && (pass != 2 || fps <= 25.5), @"active GPU rendering within rate cap");
    }
    [defaults removeObjectForKey:@"FrameRate"];
    [defaults synchronize];
}


int main(int argc, const char *argv[]) {
    @autoreleasepool {
        BOOL visible = argc == 3 && strcmp(argv[2], "--visible")==0;
        BOOL options = argc == 3 && strcmp(argv[2], "--options")==0;
        if (argc != 2 && !visible && !options) {
            fprintf(stderr,"usage: HostCheck bundle.saver [--visible|--options]\n");
            return 2;
        }
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [NSApp finishLaunching];
        NSBundle *bundle = [NSBundle bundleWithURL:[NSURL fileURLWithPath:@(argv[1]) isDirectory:YES]];
        Class cls = bundle.principalClass;
        check([cls isSubclassOfClass:ScreenSaverView.class], @"loaded ScreenSaverView from bundle");
        if (options) { exerciseOptions(bundle); return 0; }
        exercise(cls, YES, visible);
        exercise(cls, NO, visible);
        if (!visible) puts("SKIP window server presentation (offscreen)");
    }
    return 0;
}
