#import "CinematicSettings.h"

static NSString *const FrameRateKey = @"FrameRate";

@implementation SlipstreamCinematicSettings

+ (ScreenSaverDefaults *)defaultsForBundle:(NSBundle *)bundle {
    return [ScreenSaverDefaults defaultsForModuleWithName:bundle.bundleIdentifier];
}

+ (NSInteger)frameRateForBundle:(NSBundle *)bundle {
    return [[self defaultsForBundle:bundle] integerForKey:FrameRateKey] == 24 ? 24 : 60;
}

+ (void)saveFrameRate:(NSInteger)frameRate forBundle:(NSBundle *)bundle {
    ScreenSaverDefaults *defaults = [self defaultsForBundle:bundle];
    [defaults setInteger:frameRate forKey:FrameRateKey];
    [defaults synchronize];
}

+ (NSWindow *)sheetForCurrentFrameRate:(NSInteger)frameRate
                                target:(id)target
                       frameRateControl:(NSPopUpButton **)control
                              okAction:(SEL)okAction
                          cancelAction:(SEL)cancelAction {
    NSWindow *sheet = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 380, 158)
                                                  styleMask:NSWindowStyleMaskTitled
                                                    backing:NSBackingStoreBuffered
                                                      defer:YES];
    sheet.title = @"Screen Saver Options";
    NSView *content = sheet.contentView;

    NSTextField *label = [NSTextField labelWithString:@"Frame Rate"];
    label.frame = NSMakeRect(24, 103, 102, 22);
    [content addSubview:label];

    NSPopUpButton *popup = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(132, 99, 216, 28)
                                                     pullsDown:NO];
    [popup setAccessibilityLabel:@"Frame rate"];
    [popup addItemWithTitle:@"Smooth (60 fps)"];
    [popup addItemWithTitle:@"Cinematic (24 fps)"];
    [popup selectItemAtIndex:(frameRate == 24 ? 1 : 0)];
    [content addSubview:popup];
    if (control) *control = popup;

    NSTextField *detail = [NSTextField labelWithString:@"Cinematic keeps the same flight speed."];
    detail.font = [NSFont systemFontOfSize:11.0];
    detail.textColor = NSColor.secondaryLabelColor;
    detail.frame = NSMakeRect(24, 70, 330, 18);
    [content addSubview:detail];

    NSButton *cancel = [NSButton buttonWithTitle:@"Cancel" target:target action:cancelAction];
    cancel.frame = NSMakeRect(198, 18, 80, 30);
    cancel.bezelStyle = NSBezelStyleRounded;
    cancel.keyEquivalent = @"\e";
    [content addSubview:cancel];

    NSButton *save = [NSButton buttonWithTitle:@"Save" target:target action:okAction];
    save.frame = NSMakeRect(286, 18, 62, 30);
    save.bezelStyle = NSBezelStyleRounded;
    save.keyEquivalent = @"\r";
    [content addSubview:save];

    sheet.initialFirstResponder = popup;
    return sheet;
}

+ (NSInteger)frameRateFromPopup:(NSPopUpButton *)popup {
    return popup.indexOfSelectedItem == 1 ? 24 : 60;
}

@end
