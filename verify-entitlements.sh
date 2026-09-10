#!/bin/bash
# Script to verify the built app has correct entitlements

set -e

ARCHIVE_PATH="build/WiFiBuddy.xcarchive/Products/Applications/WiFiBuddy.app"

echo "🔍 Verifying entitlements in WiFiBuddy.app..."
echo ""

if [ ! -d "$ARCHIVE_PATH" ]; then
    echo "❌ Archive not found at: $ARCHIVE_PATH"
    echo "   Please build the archive first in Xcode:"
    echo "   Product > Archive"
    exit 1
fi

echo "📦 Archive found"
echo ""

echo "🔐 Extracting entitlements..."
ENTITLEMENTS=$(codesign -d --entitlements - --xml "$ARCHIVE_PATH" 2>&1 | grep -A 100 "<?xml")

echo "$ENTITLEMENTS"
echo ""

# Check for required entitlements
echo "✅ Required entitlements:"
echo "$ENTITLEMENTS" | grep -q "com.apple.security.app-sandbox" && echo "  ✓ com.apple.security.app-sandbox"
echo "$ENTITLEMENTS" | grep -q "com.apple.security.network.client" && echo "  ✓ com.apple.security.network.client"
echo "$ENTITLEMENTS" | grep -q "com.apple.security.personal-information.location" && echo "  ✓ com.apple.security.personal-information.location"
echo ""

# Check for forbidden entitlement
echo "🚫 Checking for forbidden entitlements:"
if echo "$ENTITLEMENTS" | grep -q "com.apple.security.network.server"; then
    echo "  ❌ FOUND: com.apple.security.network.server"
    echo ""
    echo "⚠️  PROBLEM: The network.server entitlement is still present!"
    echo "   This will cause App Store rejection."
    echo ""
    echo "   Fix steps:"
    echo "   1. Open WiFiBuddy.xcodeproj in Xcode"
    echo "   2. Select WiFiBuddy target"
    echo "   3. Go to 'Signing & Capabilities' tab"
    echo "   4. Remove 'Incoming Connections (Server)' capability if present"
    echo "   5. Clean build folder: Product > Clean Build Folder"
    echo "   6. Archive again: Product > Archive"
    echo ""
    exit 1
else
    echo "  ✓ com.apple.security.network.server NOT found (correct!)"
    echo ""
    echo "✅ SUCCESS! Entitlements are correct for App Store submission."
fi
