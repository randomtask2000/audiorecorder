#!/bin/bash

echo "Building AudioRecorder app..."

# Clean previous build
rm -rf build/

# Build the app
xcodebuild -project AudioRecorder/AudioRecorder.xcodeproj \
           -scheme AudioRecorder \
           -configuration Release \
           -derivedDataPath build \
           clean build

# Check if build was successful
if [ $? -eq 0 ]; then
    echo "Build successful!"
    echo "App location: build/Build/Products/Release/AudioRecorder.app"
    
    # Copy to Applications folder (optional)
    read -p "Do you want to copy the app to /Applications? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        cp -R build/Build/Products/Release/AudioRecorder.app /Applications/
        echo "App copied to /Applications/AudioRecorder.app"
        echo "You can now run the app from your Applications folder!"
    fi
else
    echo "Build failed. Please check the error messages above."
    exit 1
fi