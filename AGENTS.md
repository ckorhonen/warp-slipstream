# Working on Slipstream

## Review

The owner has granted `ckorhonen/warp-slipstream` a standing exception to the PR Lens requirement. Use independent review and run the relevant project checks before merging. Verify the reviewed commit and address open review comments. A merge still requires the owner's authorization.

## Release checks

- Build the Mac saver with `./build.sh` and run `./build/HostCheck "$PWD/Output/Slipstream.saver"`.
- For visual changes, check the Mac viewer and Apple TV targets against the shared shader. Document simulator and hardware coverage separately.
- Keep binaries and signing material out of Git. Put signed downloads and the matching MP4 in GitHub Releases. Check the links in the README and verify the downloaded files against the release checksums.
