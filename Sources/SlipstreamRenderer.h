#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>

@interface SlipstreamRenderer : NSObject
@property(nonatomic, readonly) id<MTLDevice> device;
- (instancetype)initWithResources:(NSURL *)directory error:(NSError **)error;
// Both the window and the offscreen export explicitly commit the encoded buffer.
- (id<MTLCommandBuffer>)encodeInto:(id<MTLTexture>)texture
                         atSeconds:(double)seconds
                          drawable:(id<CAMetalDrawable>)drawable;
@end
