#import <AppKit/AppKit.h>
#import <ScreenSaver/ScreenSaver.h>

@interface SlipstreamCinematicSettings : NSObject
+ (NSInteger)frameRateForBundle:(NSBundle *)bundle;
+ (void)saveFrameRate:(NSInteger)frameRate forBundle:(NSBundle *)bundle;
+ (NSWindow *)sheetForCurrentFrameRate:(NSInteger)frameRate
                                target:(id)target
                       frameRateControl:(NSPopUpButton **)control
                              okAction:(SEL)okAction
                          cancelAction:(SEL)cancelAction;
+ (NSInteger)frameRateFromPopup:(NSPopUpButton *)popup;
@end
