#!/bin/sh
# Draws the Play listing. Play wants the pictures without transparency.
set -e
cd "$(dirname "$0")/../.."
flutter test tool/store/listing_test.dart
python3 -c "
import glob
from PIL import Image
for f in glob.glob('android/fastlane/metadata/android/en-GB/images/**/*.png', recursive=True):
    Image.open(f).convert('RGB').save(f)
"
# Tablets get the same pictures, or Play keeps showing old ones there.
cd android/fastlane/metadata/android/en-GB/images
for t in sevenInchScreenshots tenInchScreenshots; do rm -rf $t; cp -R phoneScreenshots $t; done
