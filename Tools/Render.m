#import "SlipstreamRenderer.h"

static int fail(NSString *message) {
    fprintf(stderr, "%s\n", message.UTF8String);
    return 1;
}

// Emit raw top-down BGRA, with exactly the timestamps requested by the caller.
int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc != 7) return fail(@"Usage: render bundle.saver width height start frames fps > frames.bgra");
        int w = atoi(argv[2]), h = atoi(argv[3]), frames = atoi(argv[5]);
        double start = atof(argv[4]), fps = atof(argv[6]);
        if (w < 1 || w > 16384 || h < 1 || h > 16384 || start < 0 || frames < 1 || fps <= 0)
            return fail(@"Invalid capture settings");
        NSError *error = nil;
        NSURL *path = [NSURL fileURLWithPath:@(argv[1]) isDirectory:YES];
        NSBundle *bundle = [NSBundle bundleWithURL:path];
        if (![bundle loadAndReturnError:&error]) return fail(error.localizedDescription ?: @"Bundle load failed");
        Class cls = [bundle classNamed:@"SlipstreamRenderer"];
        if (!cls) return fail(@"Renderer missing");
        SlipstreamRenderer *r = [[cls alloc] initWithResources:bundle.resourceURL error:&error];
        if (!r) return fail(error.localizedDescription);
        MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                                                width:w height:h mipmapped:NO];
        d.usage = MTLTextureUsageRenderTarget;
        id<MTLTexture> frame = [r.device newTextureWithDescriptor:d];
        NSMutableData *buffer = [NSMutableData dataWithLength:4ul*w*h];
        if (!frame || !buffer) return fail(@"Frame allocation failed");
        double gpu = 0;
        for (int f = 0; f < frames; f++) @autoreleasepool {
            id<MTLCommandBuffer> cmd = [r encodeInto:frame atSeconds:start + f/fps drawable:nil];
            // Make GPU results visible to the CPU on Intel and external GPUs.
            if (frame.storageMode == MTLStorageModeManaged) {
                id<MTLBlitCommandEncoder> blit = [cmd blitCommandEncoder];
                [blit synchronizeResource:frame];
                [blit endEncoding];
            }
            [cmd commit];
            [cmd waitUntilCompleted];
            if (cmd.status != MTLCommandBufferStatusCompleted) return fail(cmd.error.localizedDescription ?: @"Render failed");
            gpu += cmd.GPUEndTime - cmd.GPUStartTime;
            [frame getBytes:buffer.mutableBytes bytesPerRow:w*4 fromRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0];
            if (fwrite(buffer.bytes, 1, buffer.length, stdout) != buffer.length) return fail(@"Frame write failed");
        }
        fprintf(stderr,"Rendered %d frames at %dx%d. Mean GPU time %.3f ms\n",frames,w,h,1000*gpu/frames);
    }
    return 0;
}
