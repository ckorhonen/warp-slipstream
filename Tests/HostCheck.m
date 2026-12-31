#import <AppKit/AppKit.h>
#import <ScreenSaver/ScreenSaver.h>
#import <QuartzCore/QuartzCore.h>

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
    pump(.1);
    NSUInteger paused = frames(view, @"completedFrames");
    pump(.12);
    check(!view.isAnimating && frames(view, @"completedFrames")==paused, @"paused with a stable frame count");
    [view startAnimation];
    pump(.35);
    check(view.isAnimating && frames(view, @"completedFrames")>paused+1, @"resumed GPU rendering");
    [view stopAnimation];
    [window orderOut:nil];
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        BOOL visible = argc == 3 && strcmp(argv[2], "--visible")==0;
        if (argc != 2 && !visible) {
            fprintf(stderr,"usage: HostCheck bundle.saver [--visible]\n");
            return 2;
        }
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [NSApp finishLaunching];
        NSBundle *bundle = [NSBundle bundleWithURL:[NSURL fileURLWithPath:@(argv[1]) isDirectory:YES]];
        Class cls = bundle.principalClass;
        check([cls isSubclassOfClass:ScreenSaverView.class], @"loaded ScreenSaverView from bundle");
        exercise(cls, YES, visible);
        exercise(cls, NO, visible);
        if (!visible) puts("SKIP window server presentation (offscreen)");
    }
    return 0;
}
