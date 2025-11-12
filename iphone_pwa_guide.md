# iPhone PWA Installation & Usage Guide

## Prerequisites
- iPhone running iOS 16.4+ (for best PWA support)
- Safari browser (required for PWA installation on iOS)
- Internet connection

## Installation Steps

### 1. Initial Access
1. Open **Safari** on your iPhone (not Chrome or other browsers)
2. Navigate to `https://yourdomain.com`
3. Allow the page to fully load

### 2. Add to Home Screen
1. Tap the **Share** button (square with arrow pointing up) at the bottom
2. Scroll down and tap **"Add to Home Screen"**
3. Edit the name if desired (default: "macOS Remote")
4. Tap **"Add"** in the top right corner

### 3. Launch the PWA
1. Find the new app icon on your home screen
2. Tap to launch in fullscreen mode (no Safari UI)
3. The app will load with native-like appearance

## Using macOS Remote on iPhone

### First Time Setup
1. Login to WordPress if prompted
2. Navigate to the page with the Kasm embed
3. The macOS desktop will load in an iframe
4. Tap to interact with the macOS interface

### Touch Gestures for macOS Control

| Gesture | Action |
|---------|--------|
| Single tap | Left click |
| Tap and hold | Right click |
| Two-finger tap | Right click (alternative) |
| Pinch to zoom | Zoom in/out (if enabled) |
| Two-finger scroll | Scroll up/down |
| Three-finger swipe left/right | Navigate back/forward |

### Keyboard Access
1. Tap any text field in macOS
2. iPhone keyboard will appear automatically
3. Tap outside text field to dismiss keyboard

### Performance Tips
1. **Use WiFi**: Cellular data may be slow for desktop streaming
2. **Close other apps**: Free up iPhone memory
3. **Landscape mode**: Better for desktop view
4. **Adjust quality**: Lower quality if lagging (configure in Kasm settings)

### Fullscreen Mode
- Swipe up from bottom to access iPhone controls
- Swipe down from top-right for Control Center
- The PWA stays in fullscreen when switching apps

## Offline Capability
The PWA caches static assets for faster loading:
- WordPress theme files
- JavaScript/CSS files
- PWA manifest

**Note**: The macOS desktop itself requires internet connection.

## Troubleshooting

### App Not Installing
- Ensure you're using Safari (not Chrome/Firefox)
- Clear Safari cache: Settings → Safari → Clear History
- Update iOS: Settings → General → Software Update

### Connection Issues
- Check internet connection
- Verify domain is accessible: `https://yourdomain.com`
- Check Kasm service is running on server
- Check macOS VM is running

### Performance Issues
- **Reduce quality**: In Kasm settings, lower video quality
- **Restart app**: Close PWA completely and relaunch
- **Restart iPhone**: Sometimes helps with memory issues
- **Check bandwidth**: Use WiFi speed test app

### Touch Issues
- Enable touch calibration in Kasm workspace settings
- Update PWA: Delete and reinstall from Safari
- Check if macOS screen resolution is too high

## Advanced Features

### Clipboard Sharing
1. Copy text in macOS
2. Paste directly on iPhone (and vice versa)
3. Requires clipboard permission in Kasm settings

### File Transfer
1. Use the upload button in Kasm toolbar
2. Select files from iPhone
3. Files appear in macOS Downloads folder

### Multiple Sessions
- PWA supports multiple tabs/windows
- Each tab maintains separate session
- Useful for different workspaces

## Security Considerations

### HTTPS Required
- PWA only works with HTTPS (SSL certificate)
- Self-signed certificates won't work on iOS

### Authentication
- WordPress login protects access
- Add Kasm authentication for additional security
- Consider 2FA plugin for WordPress

### Network Security
- Use VPN when on public WiFi
- Enable Kasm session timeout
- Regularly update all components

## Updating the PWA

### When Updates Available
1. You'll see prompt: "New version available"
2. Tap "Update" to refresh
3. Or manually: Delete app → Reinstall from Safari

### Force Update
1. Open in Safari: `https://yourdomain.com`
2. Clear website data: Safari → Settings → yourdomain.com → Clear
3. Reinstall PWA

## Limitations

### iOS Restrictions
- Can't change default browser for PWA links
- Background refresh limited by iOS
- Push notifications require additional setup
- File system access limited

### Performance
- Streaming quality depends on network speed
- Battery drain higher than native apps
- Limited to iPhone screen resolution

## Optimization Tips

### Best Settings for iPhone
**Kasm Configuration:**
- Resolution: 1920x1080 or 1280x720
- Frame rate: 30 FPS (balance quality/performance)
- Quality: Medium (adjust based on connection)

**iPhone Settings:**
- Enable "Auto-Lock: Never" when using
- Disable Low Power Mode
- Close background apps

## Alternative Access Methods

### Safari Browser Mode
- Access without PWA installation
- Use Safari in fullscreen mode
- Tap AA → Request Desktop Website

### Other Devices
- Same PWA works on iPad
- Works on Android (Chrome)
- Desktop browsers supported

## Getting Help

### Logs and Diagnostics
1. Safari Debug Console:
   - Settings → Safari → Advanced → Web Inspector
   - Connect to Mac with cable
   - Enable debugging

2. Check Kasm logs on server:
   ```bash
   docker logs kasm_web
   ```

3. Check nginx logs:
   ```bash
   sudo tail -f /var/log/nginx/wordpress-kasm-error.log
   ```

### Common Error Messages

| Error | Solution |
|-------|----------|
| "Unable to connect" | Check server is running |
| "Session expired" | Re-login to WordPress |
| "Certificate error" | Verify SSL certificate is valid |
| "WebSocket closed" | Check network stability |

---

## Quick Reference Card

**Installation**: Safari → Share → Add to Home Screen

**Launch**: Tap home screen icon

**Controls**: 
- Tap = Left click
- Hold = Right click
- Pinch = Zoom

**Exit**: Swipe up from bottom → Close app

**Update**: Delete → Reinstall from Safari

---

*For technical support, check server logs and ensure all services are running.*
