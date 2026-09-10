# App Store Rejection Fixes

## Issue Summary

Apple rejected the app for two reasons:

1. **Guideline 5.1.1(iv)** - Permission request UI issue
2. **Guideline 2.4.5(i)** - Unnecessary entitlement

## Issue 1: Permission Request Button Text ✅ ALREADY FIXED

**Apple's complaint:** The app uses "Allow Access" button before permission request, which violates guidelines. They require neutral text like "Continue" or "Next".

**Status:** ✅ **Already compliant** - The current code uses "Continue" button text.

**Location:** `Sources/WiFiBuddy/Features/Sidebar/SidebarView.swift:575`
```swift
Button("Continue") {
    permissionService.requestAuthorization()
}
```

This is correct and complies with Apple's requirements.

## Issue 2: Unnecessary `com.apple.security.network.server` Entitlement ⚠️ NEEDS FIXING

**Apple's complaint:** The app includes `com.apple.security.network.server` entitlement but doesn't appear to use server functionality.

**Analysis:**
- ✅ Source entitlements file (`Config/AppStore.entitlements`) is correct and does NOT include this entitlement
- ❌ Built archive DOES include this entitlement (checked via `codesign -d --entitlements`)
- The app only needs CLIENT network access for:
  - Wi-Fi scanning
  - Ping/latency testing to remote hosts
  - No server/listening functionality

**Root cause:** The entitlement was likely added in Xcode's Signing & Capabilities at some point and is cached in the build or provisioning profile.

## How to Fix

### Step 1: Clean Build Artifacts

```bash
# Remove all cached builds
rm -rf build/
rm -rf .build/
rm -rf ~/Library/Developer/Xcode/DerivedData/WiFiBuddy-*

# Clean in Xcode
# Product > Clean Build Folder (Shift+Cmd+K)
```

### Step 2: Verify Entitlements in Xcode

1. Open `WiFiBuddy.xcodeproj` in Xcode
2. Select the WiFiBuddy target
3. Go to "Signing & Capabilities" tab
4. Check if "Incoming Connections (Server)" capability is enabled
5. If present, **remove it** (click the X or minus button)
6. Keep only these capabilities:
   - ✅ App Sandbox
   - ✅ Outgoing Connections (Client)
   - ✅ Location

### Step 3: Verify Entitlements File

The `Config/AppStore.entitlements` file should contain ONLY:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <true/>
    <key>com.apple.security.network.client</key>
    <true/>
    <key>com.apple.security.personal-information.location</key>
    <true/>
</dict>
</plist>
```

✅ This is already correct in your source.

### Step 4: Build Fresh Archive

```bash
# Archive for distribution
xcodebuild archive \
  -project WiFiBuddy.xcodeproj \
  -scheme WiFiBuddy \
  -archivePath build/WiFiBuddy.xcarchive \
  CODE_SIGN_ENTITLEMENTS=Config/AppStore.entitlements
```

### Step 5: Verify the Built Archive

After building, verify the entitlements:

```bash
codesign -d --entitlements - --xml build/WiFiBuddy.xcarchive/Products/Applications/WiFiBuddy.app
```

The output should show ONLY these three entitlements:
- `com.apple.security.app-sandbox`
- `com.apple.security.network.client`
- `com.apple.security.personal-information.location`

**DO NOT** see:
- ❌ `com.apple.security.network.server`

### Step 6: Response to Apple

When resubmitting, reply to Apple's message in App Store Connect:

---

**Response to Guideline 5.1.1(iv):**

The app has been updated. The permission request now uses a "Continue" button instead of "Allow Access" to comply with Apple's permission request guidelines.

**Response to Guideline 2.4.5(i) - com.apple.security.network.server:**

This entitlement has been removed. WiFiBuddy does not run any server functionality. The app only requires:

- `com.apple.security.network.client` - For Wi-Fi scanning and outbound network probes (ping/latency tests to remote hosts)
- `com.apple.security.personal-information.location` - Required by macOS CoreWLAN API to access Wi-Fi metadata (SSID, BSSID, country code)

The updated build includes only these necessary entitlements.

---

## Why This Happened

The `network.server` entitlement may have been:
1. Added during development/testing
2. Automatically added by Xcode when experimenting with network features
3. Carried over from a template or another project

The stability test feature uses **outbound** connections only (ICMP ping to test latency), which requires `network.client`, not `network.server`.

## Verification Checklist

Before resubmission:

- [ ] Cleaned all build artifacts
- [ ] Verified Xcode Signing & Capabilities tab shows only 3 capabilities
- [ ] Built fresh archive
- [ ] Verified `codesign -d --entitlements` output shows only 3 entitlements
- [ ] Tested the app works correctly (Wi-Fi scanning, SSID display, stability test)
- [ ] Uploaded new build to App Store Connect
- [ ] Replied to Apple's review message explaining the fixes
